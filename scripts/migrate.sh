#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
MIGRATIONS_DIR="${MIGRATIONS_DIR:-$ROOT_DIR/migrations}"

if [ -f "$ROOT_DIR/.env" ]; then
  while IFS= read -r line || [ -n "$line" ]; do
    line="${line%%$'\r'}"
    case "$line" in
      ''|\#*) continue ;;
    esac
    if [[ "$line" == *"="* ]]; then
      key="${line%%=*}"
      val="${line#*=}"
      key="$(printf '%s' "$key" | xargs)"
      val="$(printf '%s' "$val" | sed -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//')"
      if [ -z "${!key:-}" ]; then
        export "$key=$val"
      fi
    fi
  done < "$ROOT_DIR/.env"
fi

run_psql() {
  if [ -n "${DATABASE_URL:-}" ]; then
    psql -w -d "$DATABASE_URL" "$@"
  else
    : "${DB_HOST:=localhost}"
    : "${DB_PORT:=5432}"
    : "${DB_USER:=postgres}"
    : "${DB_NAME:=tracking_cf}"
    export PGPASSWORD="${DB_PASSWORD:-}"
    if [ "${DB_SSL:-false}" = "true" ]; then
      export PGSSLMODE="${PGSSLMODE:-require}"
    fi
    psql -w -h "$DB_HOST" -p "$DB_PORT" -U "$DB_USER" -d "$DB_NAME" "$@"
  fi
}

echo "Ensuring schema_migrations table exists..."
run_psql -v ON_ERROR_STOP=1 -q <<'SQL'
CREATE TABLE IF NOT EXISTS schema_migrations (
    version VARCHAR(255) PRIMARY KEY,
    filename VARCHAR(255) NOT NULL,
    applied_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);
SQL

mapfile -t migration_files < <(find "$MIGRATIONS_DIR" -maxdepth 1 -type f -name '[0-9]*_*.sql' | sort -V)

if [ ${#migration_files[@]} -eq 0 ]; then
  echo "No migration files found in $MIGRATIONS_DIR"
  exit 0
fi

applied_count=0
skipped_count=0

for file in "${migration_files[@]}"; do
  filename="$(basename "$file")"
  version="${filename%%_*}"

  already_applied="$(run_psql -tAc "SELECT 1 FROM schema_migrations WHERE version = '$version' LIMIT 1;")"
  if [ "$already_applied" = "1" ]; then
    echo "[SKIP] $filename (version $version already applied)"
    skipped_count=$((skipped_count + 1))
    continue
  fi

  echo "[APPLY] $filename (version $version)..."
  run_psql -v ON_ERROR_STOP=1 --single-transaction -f "$file" >/dev/null
  run_psql -v ON_ERROR_STOP=1 -q -c "INSERT INTO schema_migrations (version, filename) VALUES ('$version', '$filename');"
  echo "[OK] $filename"
  applied_count=$((applied_count + 1))
done

echo "Done. Applied: $applied_count, Skipped: $skipped_count."
