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
  sudo bash scripts/sub2api/verify-upgrade.sh <expected-version> <base-url> <candidate-dist-dir|docker:image>

Environment:
  APP_CONTAINER=sub2api
  DB_CONTAINER=sub2api-postgres
  ROLLBACK_IMAGE=sub2api:rollback-before-<tag>
  EXPECTED_DB_MIGRATIONS=242,243,244,245
EOF
  exit 2
fi

failures=0
tmp_dir="$(mktemp -d)"
trap 'rm -rf "$tmp_dir"' EXIT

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
  curl -sS --max-time 20 -o /dev/null -w '%{http_code}' "$BASE_URL$path" 2>/dev/null || printf '000'
}

DIST_MODE=""
DIST_IMAGE=""
DIST_IMAGE_ID=""

if [[ "$DIST_DIR" == docker:* ]]; then
  DIST_MODE=docker
  DIST_IMAGE="${DIST_DIR#docker:}"
  if [[ -z "$DIST_IMAGE" ]]; then
    fail "docker image was not supplied after docker:"
  elif docker image inspect "$DIST_IMAGE" >/dev/null 2>&1; then
    DIST_IMAGE_ID="$(docker image inspect "$DIST_IMAGE" --format '{{.Id}}')"
    ok "candidate image exists: $DIST_IMAGE"
  else
    fail "candidate image not found: $DIST_IMAGE"
  fi
elif [[ -d "$DIST_DIR" ]]; then
  DIST_MODE=directory
else
  fail "candidate dist directory not found: $DIST_DIR"
fi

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
  image_id=""
fi

version_output="$(docker exec "$APP_CONTAINER" /app/sub2api -version 2>&1 || true)"
if grep -Fq "$EXPECTED_VERSION" <<<"$version_output"; then
  ok "application version contains $EXPECTED_VERSION"
else
  fail "application version does not contain $EXPECTED_VERSION: $(head -1 <<<"$version_output")"
fi

if [[ "$DIST_MODE" == docker && -n "$DIST_IMAGE_ID" ]]; then
  if [[ "$DIST_IMAGE_ID" == "$image_id" ]]; then
    ok "running image matches candidate image"
  else
    fail "running image does not match candidate image: running=$image_id candidate=$DIST_IMAGE_ID"
  fi

  candidate_binary_hash="$(docker run --rm --entrypoint sha256sum "$DIST_IMAGE" /app/sub2api 2>/dev/null | awk '{print $1}' || true)"
  running_binary_hash="$(docker exec "$APP_CONTAINER" sha256sum /app/sub2api 2>/dev/null | awk '{print $1}' || true)"
  if [[ -n "$candidate_binary_hash" && "$candidate_binary_hash" == "$running_binary_hash" ]]; then
    ok "running binary matches candidate image"
  else
    fail "running binary does not match candidate image: running=${running_binary_hash:-missing} candidate=${candidate_binary_hash:-missing}"
  fi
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
    migration_status=0
    migration_output="$(docker exec "$DB_CONTAINER" psql -U "$db_user" -d "$db_name" -Atc "select filename from schema_migrations order by applied_at;" 2>&1)" || migration_status=$?
    if (( migration_status != 0 )); then
      fail "unable to query schema_migrations without exposing credentials"
      printf '%s\n' "$migration_output" | head -5
    else
      printf '%s\n' "$migration_output" | tail -10
      IFS=',' read -ra expected_migrations <<<"$EXPECTED_DB_MIGRATIONS"
      for migration in "${expected_migrations[@]}"; do
        migration="${migration//[[:space:]]/}"
        [[ -n "$migration" ]] || continue
        if grep -Eq "^${migration}([^0-9]|$)" <<<"$migration_output"; then
          ok "database migration present: $migration"
        else
          fail "database migration missing: $migration"
        fi
      done
    fi
  else
    fail "unable to read database identity without exposing credentials"
  fi
else
  fail "database container missing: $DB_CONTAINER"
fi

section "CSP"
curl -sS --max-time 20 -D "$tmp_dir/headers.txt" -o /dev/null "$BASE_URL/" >/dev/null 2>&1 || true
csp="$(tr -d '\r' <"$tmp_dir/headers.txt" | awk 'BEGIN{IGNORECASE=1} /^content-security-policy:/ {print}')"
if [[ "$csp" == *"media-src 'self' blob: data: https:"* ]]; then
  ok "media-src CSP rule present"
else
  fail "media-src CSP rule missing"
fi

if [[ "$DIST_MODE" == directory ]]; then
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
      if ! curl -fsS --max-time 20 "$BASE_URL$asset" -o "$remote_file"; then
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
fi

section "Customization keywords"
declare -a frontend_keywords=(
  "生图工作台"
  "视频工作台"
  "创作画布"
  "商品换背景"
  "继续改这张"
  "服务器每位用户仅保留最近 2 个视频"
)
declare -a binary_keywords=(
  "生图工作台"
  "视频工作台"
  "创作画布"
  "商品换背景"
  "继续改这张"
  "服务器每位用户仅保留最近 2 个视频"
  "image_studio_model_priority"
)

if [[ "$DIST_MODE" == docker && -n "$DIST_IMAGE" ]]; then
  for keyword in "${binary_keywords[@]}"; do
    if docker run --rm --entrypoint /bin/sh "$DIST_IMAGE" -c \
      'grep -aFq "$1" /app/sub2api' sh "$keyword" >/dev/null 2>&1; then
      ok "candidate image contains keyword: $keyword"
    else
      fail "candidate image is missing keyword: $keyword"
    fi
  done
fi

if [[ "$DIST_MODE" == directory ]]; then
  for keyword in "${frontend_keywords[@]}"; do
    matches="$(grep -R -l -a -F "$keyword" "$DIST_DIR/assets" 2>/dev/null | head -3 || true)"
    if [[ -z "$matches" ]]; then
      fail "keyword missing from built frontend: $keyword"
      continue
    fi
    ok "keyword present in build: $keyword"
    while IFS= read -r match; do
      [[ -n "$match" ]] || continue
      remote_path="/assets/$(basename "$match")"
      if curl -fsS --max-time 20 "$BASE_URL$remote_path" -o "$tmp_dir/keyword-asset.js" \
        && grep -aFq "$keyword" "$tmp_dir/keyword-asset.js"; then
        ok "keyword served publicly: $keyword via $remote_path"
      else
        fail "keyword not confirmed on public asset: $keyword via $remote_path"
      fi
    done <<<"$matches"
  done
fi

section "Boundary containers and rollback"
for boundary in "$DB_CONTAINER" sub2api-redis sub2api-caddy; do
  if docker inspect "$boundary" >/dev/null 2>&1; then
    boundary_status="$(docker inspect "$boundary" --format '{{.State.Status}}')"
    boundary_health="$(docker inspect "$boundary" --format '{{if .State.Health}}{{.State.Health.Status}}{{else}}n/a{{end}}')"
    printf '%s status=%s health=%s\n' "$boundary" "$boundary_status" "$boundary_health"
    [[ "$boundary_status" == "running" ]] || fail "$boundary is not running"
    [[ "$boundary_health" == "healthy" || "$boundary_health" == "n/a" ]] || fail "$boundary health is $boundary_health"
  else
    fail "boundary container missing: $boundary"
  fi
done

xianyu_output="$(docker ps --format '{{.Names}}|{{.Status}}' | grep '^xianyu-' || true)"
if [[ -z "$xianyu_output" ]]; then
  fail "no xianyu containers found"
else
  while IFS='|' read -r name status; do
    [[ -n "$name" ]] || continue
    printf '%s %s\n' "$name" "$status"
    [[ "$status" == Up* ]] || fail "$name is not running"
    [[ "$status" == *"(unhealthy)"* ]] && fail "$name is unhealthy"
  done <<<"$xianyu_output"
fi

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
