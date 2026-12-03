#!/usr/bin/env sh
# Resets the LOCAL compose MariaDB to the test data in docker/mariadb/init/02-seed.sql.
# Wipes all users, events and registrations in that container. It only talks to the compose `mariadb` service,
# using the credentials from the container's own environment, so it cannot reach a shared or prod database.
set -eu

cd "$(dirname "$0")/.."

docker compose exec -T mariadb sh -c 'mariadb -u"$MARIADB_USER" -p"$MARIADB_PASSWORD" "$MARIADB_DATABASE"' \
  < docker/mariadb/init/02-seed.sql

echo "Local test data loaded. Admin: admin@example.test / admin123, players: player1..3@example.test / player123"
