#!/usr/bin/env bash
set -euo pipefail

EXPECTED_VERSION="${1:-}"
BASE_URL="${2:-}"
DIST_DIR="${3:-}"
APP_CONTAINER="${APP_CONTAINER:-sub2api}"
DB_CONTAINER="${DB_CONTAINER:-sub2api-postgres}"
ROLLBACK_IMAGE="${ROLLBACK_IMAGE:-}"
EXPECTED_DB_MIGRATIONS="${EXPECTED_DB_MIGRATIONS:-242,243,244,245}"

if [[ -z "$EXPECTED_VERSION" || -z "$BASE_URL" || -z "$DIST_DIR" ]]; then
  cat <<'EOF'
Usage:
  sudo bash scripts/sub2api/verify-upgrade.sh <expected-version> <base-url> <candidate-dist-dir>

Environment:
  APP_CONTAINER=sub2api
  DB_CONTAINER=sub2api-postgres
  ROLLBACK_IMAGE=sub2api:rollback-before-<tag>
EOF
  exit 2
fi

failures=0
tmp_dir="$(mktemp -d)"
trap 'rm -rf "$tmp_dir"' EXIT

if [[ "$DIST_DIR" == docker:* ]]; then
  DIST_IMAGE="${DIST_DIR#docker:}"
  DIST_DIR="$tmp_dir/dist"
  mkdir -p "$DIST_DIR"
  cid="$(docker create "$DIST_IMAGE")"
  if ! docker cp "$cid:/app/backend/internal/web/dist/." "$DIST_DIR" >/dev/null 2>&1; then
    docker rm "$cid" >/dev/null 2>&1 || true
    printf "[FAIL] cannot extract embedded dist from image: %s\n" "$DIST_IMAGE"
    exit 1
  fi
  docker rm "$cid" >/dev/null 2>&1 || true
elif [[ ! -d "$DIST_DIR" ]]; then
  printf '[FAIL] candidate dist directory not found: %s\n' "$DIST_DIR"
  exit 1
fi


section() {
  printf '\n== %s ==\n' "$1"
}

ok() {
  printf '[OK] %s\n' "$1"
}

fail() {
  printf '[FAIL] %s\n' "$1"
  failures=$((failures + 1))
}

fetch_status() {
  local path="$1"
  curl -sS -o /dev/null -w '%{http_code}' "$BASE_URL$path" 2>/dev/null || printf '000'
}

section "Container and version"
if docker inspect "$APP_CONTAINER" >/dev/null 2>&1; then
  status="$(docker inspect "$APP_CONTAINER" --format '{{.State.Status}}')"
  health="$(docker inspect "$APP_CONTAINER" --format '{{if .State.Health}}{{.State.Health.Status}}{{else}}n/a{{end}}')"
  image="$(docker inspect "$APP_CONTAINER" --format '{{.Config.Image}}')"
  image_id="$(docker inspect "$APP_CONTAINER" --format '{{.Image}}')"
  printf 'status=%s health=%s image=%s image_id=%s\n' "$status" "$health" "$image" "$image_id"
  [[ "$status" == "running" ]] || fail "container is not running"
  [[ "$health" == "healthy" || "$health" == "n/a" ]] || fail "container health is $health"
else
  fail "container not found: $APP_CONTAINER"
fi

version_output="$(docker exec "$APP_CONTAINER" /app/sub2api -version 2>&1 || true)"
if grep -Eq "(^|[[:space:]])${EXPECTED_VERSION//./\\.}([[:space:]]|$)" <<<"$version_output"; then
  ok "application version contains $EXPECTED_VERSION"
else
  fail "application version does not contain $EXPECTED_VERSION: $(head -1 <<<"$version_output")"
fi

section "Health and routes"
for path in /health / /image-studio /video-studio /image-canvas; do
  code="$(fetch_status "$path")"
  printf '%s %s\n' "$path" "$code"
  [[ "$code" == "200" ]] || fail "$path returned $code"
done

section "Database migrations"
if docker inspect "$DB_CONTAINER" >/dev/null 2>&1; then
  db_user="$(docker exec "$DB_CONTAINER" printenv POSTGRES_USER 2>/dev/null || true)"
  db_name="$(docker exec "$DB_CONTAINER" printenv POSTGRES_DB 2>/dev/null || true)"
  if [[ -n "$db_user" && -n "$db_name" ]]; then
    migration_output="$(docker exec "$DB_CONTAINER" psql -U "$db_user" -d "$db_name" -Atc "select filename from schema_migrations order by applied_at;" 2>/dev/null || true)"
    printf "%s\n" "$migration_output" | tail -10
    IFS="," read -ra expected_migrations <<<"$EXPECTED_DB_MIGRATIONS"
    for migration in "${expected_migrations[@]}"; do
      if grep -Eq "(^|[^0-9])${migration}([^0-9]|$)" <<<"$migration_output"; then
        ok "database migration present: $migration"
      else
        fail "database migration missing: $migration"
      fi
    done
  else
    fail "unable to read database identity without exposing credentials"
  fi
else
  fail "database container missing: $DB_CONTAINER"
fi

section "CSP"
curl -sS -D "$tmp_dir/headers.txt" -o /dev/null "$BASE_URL/" >/dev/null 2>&1 || true
csp="$(tr -d '\r' <"$tmp_dir/headers.txt" | awk 'BEGIN{IGNORECASE=1} /^content-security-policy:/ {print}')"
if [[ "$csp" == *"media-src 'self' blob: data: https:"* ]]; then
  ok "media-src CSP rule present"
else
  fail "media-src CSP rule missing"
fi

section "Embedded frontend hash"
local_index=""
for candidate in "$DIST_DIR/index.html" "$DIST_DIR/../index.html"; do
  if [[ -f "$candidate" ]]; then
    local_index="$candidate"
    break
  fi
done
if [[ -z "$local_index" ]]; then
  fail "cannot find index.html under $DIST_DIR"
else
  mapfile -t entry_assets < <(grep -oE '/assets/[^" ]+\.js' "$local_index" | sort -u)
  if (( ${#entry_assets[@]} == 0 )); then
    fail "no entry JavaScript asset found in $local_index"
  fi
  for asset in "${entry_assets[@]}"; do
    local_file="$DIST_DIR${asset}"
    if [[ ! -f "$local_file" ]]; then
      fail "local asset missing: $local_file"
      continue
    fi
    remote_file="$tmp_dir/remote-asset.js"
    if ! curl -fsS "$BASE_URL$asset" -o "$remote_file"; then
      fail "unable to fetch remote asset: $asset"
      continue
    fi
    local_hash="$(sha256sum "$local_file" | awk '{print $1}')"
    remote_hash="$(sha256sum "$remote_file" | awk '{print $1}')"
    if [[ "$local_hash" == "$remote_hash" ]]; then
      ok "asset hash matches: $asset"
    else
      fail "asset hash mismatch: $asset local=$local_hash remote=$remote_hash"
    fi
  done
fi

section "Customization keywords"
declare -A keyword_checks=(
  ["生图工作台"]="image studio"
  ["视频工作台"]="video studio"
  ["创作画布"]="image canvas"
  ["商品换背景"]="image preset"
  ["继续改这张"]="continue editing"
  ["服务器每位用户仅保留最近 2 个视频"]="video retention"
)
for keyword in "${!keyword_checks[@]}"; do
  matches="$(grep -R -l -F "$keyword" "$DIST_DIR/assets" 2>/dev/null | head -3 || true)"
  if [[ -z "$matches" ]]; then
    fail "keyword missing from built frontend: $keyword (${keyword_checks[$keyword]})"
    continue
  fi
  ok "keyword present in build: $keyword"
  while IFS= read -r match; do
    [[ -n "$match" ]] || continue
    remote_path="/assets/$(basename "$match")"
    if curl -fsS "$BASE_URL$remote_path" -o "$tmp_dir/keyword-asset.js" \
      && grep -Fq "$keyword" "$tmp_dir/keyword-asset.js"; then
      ok "keyword served publicly: $keyword via $remote_path"
    else
      fail "keyword not confirmed on public asset: $keyword via $remote_path"
    fi
  done <<<"$matches"
done

section "Boundary containers and rollback"
if docker inspect "$DB_CONTAINER" >/dev/null 2>&1; then
  ok "database container exists: $DB_CONTAINER"
else
  fail "database container missing: $DB_CONTAINER"
fi

while IFS='|' read -r name status; do
  [[ -n "$name" ]] || continue
  printf '%s %s\n' "$name" "$status"
  [[ "$status" == *"(healthy)"* ]] || fail "$name is not healthy"
done < <(docker ps --format '{{.Names}}|{{.Status}}' | grep '^xianyu-' || true)

if [[ -n "$ROLLBACK_IMAGE" ]]; then
  if docker image inspect "$ROLLBACK_IMAGE" >/dev/null 2>&1; then
    ok "rollback image exists: $ROLLBACK_IMAGE"
  else
    fail "rollback image not found: $ROLLBACK_IMAGE"
  fi
else
  rollback_count="$(docker images --format '{{.Repository}}:{{.Tag}}' | grep -c '^sub2api:rollback-' || true)"
  if (( rollback_count > 0 )); then
    ok "rollback image tag found"
  else
    fail "no sub2api rollback image tag found"
  fi
fi

section "Recent application log"
docker logs --since=10m "$APP_CONTAINER" 2>&1 | tail -30 || true

printf '\nVerification result: %d failure(s)\n' "$failures"
if (( failures > 0 )); then
  exit 1
fi
printf 'Verification passed.\n'
