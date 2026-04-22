#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
BACKUP_DIR="${BACKUP_DIR:-$ROOT_DIR/backups}"
TS="$(date +%Y%m%d_%H%M%S)"

mkdir -p "$BACKUP_DIR"

read_cfg() {
  local key="$1"
  local default="$2"
  local value=""
  local line=""

  if [[ -n "${!key:-}" ]]; then
    echo "${!key}"
    return
  fi

  if [[ -f "$ROOT_DIR/.env" ]]; then
    line="$(grep -E "^${key}=" "$ROOT_DIR/.env" | tail -n1 || true)"
    if [[ -n "$line" ]]; then
      value="${line#*=}"
      value="${value%\"}"
      value="${value#\"}"
      echo "$value"
      return
    fi
  fi

  echo "$default"
}

PG_CONTAINER="${PG_CONTAINER:-shared-postgres}"
PG_USER="$(read_cfg POSTGRES_USER app)"
PG_PASSWORD="$(read_cfg POSTGRES_PASSWORD app123456)"
PG_DB="$(read_cfg POSTGRES_DB app)"
PG_FILE="$BACKUP_DIR/postgres_${PG_DB}_${TS}.sql"

MYSQL_CONTAINER="${MYSQL_CONTAINER:-shared-mysql}"
MYSQL_USER="$(read_cfg MYSQL_BACKUP_USER root)"
MYSQL_PASSWORD="$(read_cfg MYSQL_BACKUP_PASSWORD "$(read_cfg MYSQL_ROOT_PASSWORD root123456)")"
MYSQL_DB="$(read_cfg MYSQL_DATABASE app)"
MYSQL_FILE="$BACKUP_DIR/mysql_${MYSQL_DB}_${TS}.sql"

is_running() {
  docker ps --format '{{.Names}}' | grep -Fxq "$1"
}

echo "Backup directory: $BACKUP_DIR"

if is_running "$PG_CONTAINER"; then
  echo "Backing up PostgreSQL: container=$PG_CONTAINER db=$PG_DB -> $PG_FILE"
  docker exec -e PGPASSWORD="$PG_PASSWORD" "$PG_CONTAINER" \
    pg_dump -U "$PG_USER" -d "$PG_DB" > "$PG_FILE"
else
  echo "Skip PostgreSQL backup: container '$PG_CONTAINER' is not running"
fi

if is_running "$MYSQL_CONTAINER"; then
  echo "Backing up MySQL: container=$MYSQL_CONTAINER db=$MYSQL_DB -> $MYSQL_FILE"
  docker exec "$MYSQL_CONTAINER" \
    mysqldump -u"$MYSQL_USER" -p"$MYSQL_PASSWORD" "$MYSQL_DB" > "$MYSQL_FILE"
else
  echo "Skip MySQL backup: container '$MYSQL_CONTAINER' is not running"
fi

echo "Backup completed."
