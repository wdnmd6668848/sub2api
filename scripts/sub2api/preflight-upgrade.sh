#!/usr/bin/env bash
set -euo pipefail

REPO_DIR="${REPO_DIR:-/opt/sub2api}"
COMPOSE_DIR="${COMPOSE_DIR:-$REPO_DIR/deploy}"
COMPOSE_FILE="${COMPOSE_FILE:-$COMPOSE_DIR/docker-compose.local.yml}"
APP_CONTAINER="${APP_CONTAINER:-sub2api}"
DB_CONTAINER="${DB_CONTAINER:-sub2api-postgres}"
REDIS_CONTAINER="${REDIS_CONTAINER:-sub2api-redis}"
BASE_URL="${BASE_URL:-https://43.128.2.235.sslip.io}"
MIN_FREE_GB="${MIN_FREE_GB:-5}"

failures=0

section() {
  printf '\n== %s ==\n' "$1"
}

ok() {
  printf '[OK] %s\n' "$1"
}

warn() {
  printf '[WARN] %s\n' "$1"
}

fail() {
  printf '[FAIL] %s\n' "$1"
  failures=$((failures + 1))
}

need_cmd() {
  if command -v "$1" >/dev/null 2>&1; then
    ok "command available: $1"
  else
    fail "missing command: $1"
  fi
}

section "Required commands"
need_cmd git
need_cmd docker
need_cmd curl
need_cmd sha256sum
need_cmd df

if (( failures > 0 )); then
  printf '\nPreflight stopped because basic commands are missing.\n'
  exit 1
fi

section "Repository state"
if [[ -d "$REPO_DIR/.git" ]]; then
  ok "repository found: $REPO_DIR"
  git -c safe.directory="$REPO_DIR" -C "$REPO_DIR" status --short --branch
  tracked_dirty="$(git -c safe.directory="$REPO_DIR" -C "$REPO_DIR" status --porcelain --untracked-files=no || true)"
  if [[ -n "$tracked_dirty" ]]; then
    fail "tracked files are dirty; freeze the current state before upgrading"
  else
    ok "no tracked working-tree changes"
  fi
  printf 'HEAD: '
  git -c safe.directory="$REPO_DIR" -C "$REPO_DIR" rev-parse --short HEAD
  printf 'branch: '
  git -c safe.directory="$REPO_DIR" -C "$REPO_DIR" branch --show-current
  printf 'latest tags:\n'
  git -c safe.directory="$REPO_DIR" -C "$REPO_DIR" tag --sort=-version:refname | head -10
else
  fail "repository not found: $REPO_DIR"
fi

section "Deployment files"
for path in "$COMPOSE_FILE" "$COMPOSE_DIR/Caddyfile" "$COMPOSE_DIR/.env"; do
  if [[ -f "$path" ]]; then
    ok "found $path"
  else
    fail "missing $path"
  fi
done

section "Containers"
for name in "$APP_CONTAINER" "$DB_CONTAINER" "$REDIS_CONTAINER"; do
  if docker inspect "$name" >/dev/null 2>&1; then
    status="$(docker inspect "$name" --format '{{.State.Status}}')"
    image="$(docker inspect "$name" --format '{{.Config.Image}}')"
    image_id="$(docker inspect "$name" --format '{{.Image}}')"
    health="$(docker inspect "$name" --format '{{if .State.Health}}{{.State.Health.Status}}{{else}}n/a{{end}}')"
    printf '%s status=%s image=%s image_id=%s health=%s\n' "$name" "$status" "$image" "$image_id" "$health"
    if [[ "$status" != "running" ]]; then
      fail "$name is not running"
    fi
    if [[ "$health" != "healthy" && "$health" != "n/a" ]]; then
      fail "$name health is $health"
    fi
  else
    fail "container not found: $name"
  fi
done

section "Xianyu boundary"
xianyu_lines="$(docker ps --format '{{.Names}}|{{.Status}}' | grep '^xianyu-' || true)"
if [[ -z "$xianyu_lines" ]]; then
  warn "no xianyu containers detected"
else
  while IFS='|' read -r name status; do
    printf '%s %s\n' "$name" "$status"
    if [[ "$status" != *"(healthy)"* ]]; then
      fail "$name is not healthy"
    fi
  done <<<"$xianyu_lines"
fi

section "Disk"
free_gb="$(df -Pk / | awk 'NR==2 {printf "%.1f", $4/1024/1024}')"
printf 'root filesystem free: %s GB\n' "$free_gb"
if awk "BEGIN {exit !($free_gb < $MIN_FREE_GB)}"; then
  fail "free space below ${MIN_FREE_GB} GB"
fi

section "Application and database"
if docker exec "$APP_CONTAINER" /app/sub2api -version >/tmp/sub2api-preflight-version.txt 2>&1; then
  head -1 /tmp/sub2api-preflight-version.txt
else
  fail "unable to read application version"
fi

if docker exec "$DB_CONTAINER" sh -lc 'pg_isready -U "$POSTGRES_USER" -d "$POSTGRES_DB"' >/dev/null 2>&1; then
  ok "PostgreSQL is ready"
else
  fail "PostgreSQL is not ready"
fi

section "Candidate evidence (latest static audit on host)"
candidate_audit="$(find "$REPO_DIR" -maxdepth 2 -type f -name "candidate-audit-*.txt" -printf "%T@ %p\n" 2>/dev/null | sort -nr | head -1 | cut -d" " -f2- || true)
if [[ -n "$candidate_audit" ]]; then
  printf "candidate audit: %s\n" "$candidate_audit"
  if ! grep -Fq "Static candidate audit passed" "$candidate_audit"; then
    fail "candidate audit did not pass"
  elif grep -Eq "pending replay evidence:" "$candidate_audit"; then
    fail "candidate audit has unresolved replay evidence"
  else
    ok "candidate audit passed with replay evidence"
  fi
else
  fail "no candidate audit evidence found under $REPO_DIR"
fi

section "Backups"
if [[ -d "$REPO_DIR/backups" ]]; then
  find "$REPO_DIR/backups" -maxdepth 1 -type f \( -name '*.dump' -o -name '*.sql' -o -name '*.bundle' \) \
    -printf '%TY-%Tm-%Td %TH:%TM %10s %f\n' | sort | tail -10
else
  fail "backup directory not found: $REPO_DIR/backups"
fi

section "Baseline evidence"
baseline_evidence="$(find "$REPO_DIR/backups/baselines" -maxdepth 1 -type f -name "sub2api-baseline-*.txt" -printf "%T@ %p\n" 2>/dev/null | sort -nr | head -1 | cut -d" " -f2- || true)
if [[ -n "$baseline_evidence" ]]; then
  ok "server baseline evidence: $baseline_evidence"
else
  fail "no server baseline evidence found"
fi

section "Public surface"
for path in /health / /image-studio /video-studio /image-canvas; do
  code="$(curl -sS -o /dev/null -w '%{http_code}' "$BASE_URL$path" || true)"
  printf '%s %s\n' "$path" "$code"
  if [[ "$code" != "200" ]]; then
    fail "$BASE_URL$path returned $code"
  fi
done

csp="$(curl -sS -D - -o /dev/null "$BASE_URL/" | tr -d '\r' | awk 'BEGIN{IGNORECASE=1} /^content-security-policy:/ {print}')"
if [[ "$csp" == *"media-src 'self' blob: data: https:"* ]]; then
  ok "media CSP rule present"
else
  fail "media CSP rule missing or changed"
fi

printf '\nPreflight result: %d failure(s)\n' "$failures"
if (( failures > 0 )); then
  exit 1
fi
printf 'Preflight passed. Do not start the production switch until a database dump exists.\n'
