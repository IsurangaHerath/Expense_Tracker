#!/bin/sh
set -e

PGBIN=/usr/lib/postgresql/15/bin
PGDATA=/var/lib/postgresql/data

mkdir -p "$PGDATA"
chown postgres:postgres "$PGDATA"
chmod 700 "$PGDATA"

if [ ! -s "$PGDATA/PG_VERSION" ]; then
  : "${DB_PASSWORD:?DB_PASSWORD must be set}"

  echo "Initializing PostgreSQL data directory..."
  printf '%s' "$DB_PASSWORD" > /tmp/pgpw
  chmod 644 /tmp/pgpw
  runuser -u postgres -- "$PGBIN/initdb" -D "$PGDATA" -U postgres \
    --pwfile=/tmp/pgpw --auth-local=trust --auth-host=scram-sha-256 -E UTF8
  rm -f /tmp/pgpw

  runuser -u postgres -- "$PGBIN/pg_ctl" -D "$PGDATA" -w \
    -o "-c listen_addresses=127.0.0.1" start

  runuser -u postgres -- psql -v ON_ERROR_STOP=1 -v pw="$DB_PASSWORD" -d postgres <<'SQL'
CREATE ROLE expense LOGIN PASSWORD :'pw';
CREATE DATABASE expense_tracker OWNER expense;
SQL

  runuser -u postgres -- "$PGBIN/pg_ctl" -D "$PGDATA" -w stop
  echo "PostgreSQL initialized."
fi

exec /usr/bin/supervisord -n -c /etc/supervisord.conf
