#!/bin/bash
set -e

POSTGRES_DB="${POSTGRES_DB:-threatflow}"
POSTGRES_USER="${POSTGRES_USER:-threatflow}"
POSTGRES_PASSWORD="${POSTGRES_PASSWORD:-threatflow}"

# Start Postgres (Debian's postgresql package already created a default
# cluster at install time, so this just needs to be started, not initdb'd).
service postgresql start

# Wait until Postgres is accepting connections
until su postgres -c "pg_isready" > /dev/null 2>&1; do
  echo "Waiting for postgres to be ready..."
  sleep 1
done

# Create db/user only if they don't already exist yet, so restarts don't fail.
su postgres -c "psql -tc \"SELECT 1 FROM pg_roles WHERE rolname='${POSTGRES_USER}'\"" | grep -q 1 || \
  su postgres -c "psql -c \"CREATE USER ${POSTGRES_USER} WITH PASSWORD '${POSTGRES_PASSWORD}'\""

su postgres -c "psql -tc \"SELECT 1 FROM pg_database WHERE datname='${POSTGRES_DB}'\"" | grep -q 1 || \
  su postgres -c "createdb -O ${POSTGRES_USER} ${POSTGRES_DB}"

su postgres -c "psql -d ${POSTGRES_DB} -c \"GRANT ALL PRIVILEGES ON DATABASE ${POSTGRES_DB} TO ${POSTGRES_USER}\""

# Apply the schema. Uses IF NOT EXISTS-style statements in your .sql file
# to stay idempotent across container restarts — adjust threatflow.sql if needed.
su postgres -c "psql -d ${POSTGRES_DB} -f /app/threatflow/database/threatflow.sql"

# The schema above was applied as the postgres superuser, so the app's
# db user doesn't automatically have table-level access yet — grant it
# explicitly, and set default privileges so any tables added later are
# covered too.
su postgres -c "psql -d ${POSTGRES_DB} -c \"GRANT ALL PRIVILEGES ON ALL TABLES IN SCHEMA public TO ${POSTGRES_USER}\""
su postgres -c "psql -d ${POSTGRES_DB} -c \"GRANT ALL PRIVILEGES ON ALL SEQUENCES IN SCHEMA public TO ${POSTGRES_USER}\""
su postgres -c "psql -d ${POSTGRES_DB} -c \"ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT ALL ON TABLES TO ${POSTGRES_USER}\""
su postgres -c "psql -d ${POSTGRES_DB} -c \"ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT ALL ON SEQUENCES TO ${POSTGRES_USER}\""

export DATABASE_URL="postgresql://${POSTGRES_USER}:${POSTGRES_PASSWORD}@localhost:5432/${POSTGRES_DB}"

exec uvicorn threatflow.main:app --host 0.0.0.0 --port 8000