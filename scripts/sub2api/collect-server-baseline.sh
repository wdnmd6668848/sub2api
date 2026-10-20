#!/usr/bin/env bash
set -euo pipefail

# Read-only production baseline collector. It never prints secret environment values.
REPO_DIR="${REPO_DIR:-/opt/sub2api}"
COMPOSE_DIR="${COMPOSE_DIR:-$REPO_DIR/deploy}"
COMPOSE_FILE="${COMPOSE_FILE:-$COMPOSE_DIR/docker-compose.local.yml}"
OUT_DIR="${OUT_DIR:-$REPO_DIR/backups/baselines}"
APP_CONTAINER="${APP_CONTAINER:-sub2api}"
DB_CONTAINER="${DB_CONTAINER:-sub2api-postgres}"
REDIS_CONTAINER="${REDIS_CONTAINER:-sub2api-redis}"
CADDY_CONTAINER="${CADDY_CONTAINER:-sub2api-caddy}"
BASE_URL="${BASE_URL:-https://43.128.2.235.sslip.io}"

mkdir -p "$OUT_DIR"
chmod 700 "$OUT_DIR"
stamp="$(date +%Y%m%d-%H%M%S)"
out="$OUT_DIR/sub2api-baseline-$stamp.txt"
exec > >(tee "$out") 2>&1
section(){ printf "\n== %s ==\n" "$1"; }

set +e
section "Host identity"
hostname
hostname -f 2>/dev/null || true
id
date -Iseconds

section "Repository"
git -c safe.directory="$REPO_DIR" -C "$REPO_DIR" remote -v 2>/dev/null || true
git -c safe.directory="$REPO_DIR" -C "$REPO_DIR" status --short --branch 2>/dev/null || true
printf "HEAD="; git -c safe.directory="$REPO_DIR" -C "$REPO_DIR" rev-parse HEAD 2>/dev/null || true
printf "TAG="; git -c safe.directory="$REPO_DIR" -C "$REPO_DIR" describe --tags --exact-match 2>/dev/null || true
printf "MERGE_BASE_ORIGIN_MAIN="; git -c safe.directory="$REPO_DIR" -C "$REPO_DIR" merge-base HEAD origin/main 2>/dev/null || true
printf "WORKTREES\n"; git -c safe.directory="$REPO_DIR" -C "$REPO_DIR" worktree list 2>/dev/null || true

section "Deployment files"
for p in "$COMPOSE_FILE" "$COMPOSE_DIR/Caddyfile" "$COMPOSE_DIR/.env"; do
  if [[ -f "$p" ]]; then
    printf "%s size=%s sha256=" "$p" "$(stat -c %s "$p")"
    sha256sum "$p" | awk '{print $1}'
  else
    printf "[MISSING] %s\n" "$p"
  fi
done
if [[ -f "$COMPOSE_DIR/.env" ]]; then
  sed -n "s/^\([A-Za-z_][A-Za-z0-9_]*\)=.*/\1/p" "$COMPOSE_DIR/.env" | sort -u
fi

section "Containers"
docker ps -a --format "{{.Names}}|{{.Image}}|{{.Status}}|{{.Ports}}|{{.CreatedAt}}" | sort
for name in "$APP_CONTAINER" "$DB_CONTAINER" "$REDIS_CONTAINER" "$CADDY_CONTAINER"; do
  if docker inspect "$name" >/dev/null 2>&1; then
    docker inspect "$name" --format "name={{.Name}} status={{.State.Status}} health={{if .State.Health}}{{.State.Health.Status}}{{else}}n/a{{end}} image={{.Config.Image}} image_id={{.Image}} started={{.State.StartedAt}}"
  else
    printf "[MISSING] container %s\n" "$name"
  fi
done

section "Application version"
docker exec "$APP_CONTAINER" /app/sub2api -version 2>&1 | head -5 || true

section "Compose resolved app image"
docker compose -f "$COMPOSE_FILE" config --images 2>/dev/null || true

section "Migrations and data boundaries"
db_user="$(docker exec "$DB_CONTAINER" printenv POSTGRES_USER 2>/dev/null || true)"
db_name="$(docker exec "$DB_CONTAINER" printenv POSTGRES_DB 2>/dev/null || true)"
if [[ -n "$db_user" && -n "$db_name" ]]; then
  docker exec "$DB_CONTAINER" psql -U "$db_user" -d "$db_name" -Atc "select table_schema || '.' || table_name from information_schema.tables where table_name like '%migrat%' order by 1;" 2>/dev/null || true
  docker exec "$DB_CONTAINER" psql -U "$db_user" -d "$db_name" -Atc "select filename from schema_migrations order by applied_at desc limit 8;" 2>/dev/null || true
fi
du -sh "$COMPOSE_DIR/data" "$COMPOSE_DIR/postgres_data" "$COMPOSE_DIR/redis_data" 2>/dev/null || true
find "$COMPOSE_DIR/data" -maxdepth 2 -type d -print 2>/dev/null | sort | head -40 || true

section "Caddy"
docker exec "$CADDY_CONTAINER" caddy validate --config /etc/caddy/Caddyfile 2>&1 || true

section "Public surface"
for path in /health / /image-studio /video-studio /image-canvas; do
  code="$(curl -sS -o /dev/null -w "%{http_code}" "$BASE_URL$path" 2>/dev/null || printf "000")"
  printf "%s %s\n" "$path" "$code"
done
curl -sS -D - -o /dev/null "$BASE_URL/" 2>/dev/null | tr -d "\r" | grep -Ei "^(content-security-policy|cache-control|server|via):" || true

printf "\nBaseline saved to %s\n" "$out"
