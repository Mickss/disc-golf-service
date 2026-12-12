# Disc Golf Service

This is the main service for managing Disc Golf sports events and the main
repository for the shared local development environment.

## Application architecture

This application is part of microservices. It is running with Axion services:

 - Axion API gateway: https://github.com/Mickss/axion-api-gateway
 - Axion auth service: https://github.com/Mickss/axion-auth-service
 - Axion email service: https://github.com/Mickss/axion-mail-service

Ui is build with React application: https://github.com/Mickss/disc-golf-ui
   
## Run the full local stack

Requires Docker with Docker Compose. First time on Windows (WSL or Docker
Desktop)? See [docs/SETUP-WSL.md](docs/SETUP-WSL.md).

Clone all five repositories side by side:

```text
disc-golf/
├── axion-api-gateway/
├── axion-auth-service/
├── axion-mail-service/
├── disc-golf-service/
└── disc-golf-ui/
```

From `disc-golf-service/`, start the local stack:

```sh
cp .env.example .env
docker compose up --build
```

Open the UI at <http://localhost:5173>. The API gateway is available at
<http://localhost:24001>. Only the UI and gateway ports are published, bound to
localhost. MariaDB uses a local Docker volume; Flyway applies the migrations to
this local database, never to the shared test or production database.

Do not activate the `dev` or `prod` Spring profiles for this stack: those
profiles point at non-local databases. The compose environment supplies the
local database connection settings directly.

On first start MariaDB creates the production schema from
`docker/mariadb/init/01-prod-schema.sql` and marks migrations V01-V06 as applied
(they don't reproduce production, see `docs/DECISIONS.md` D9). Flyway then
applies only newer migrations. To start over, run
`docker compose down -v` (this deletes the local database volume).
Do not point this compose stack at a shared or production database.
If a migration fails, the local volume may contain a partially migrated schema.
After the migration issue is fixed, reset only this local database with
`docker compose down -v` before starting again. This permanently deletes the
local MariaDB volume.

### Test data

A fresh database is filled with fake test data from
`docker/mariadb/init/02-seed.sql` (no production data). Dates are relative to
the day the data is loaded, so every registration status is visible.

| Account | Password | Role |
|---|---|---|
| `admin@example.test` | `admin123` | ADMIN |
| `player1@example.test` … `player3@example.test` | `player123` | PLAYER |

These passwords exist only in the local database. To reset the data while the
stack is running (this deletes all local users, events and registrations):

```sh
./scripts/seed-local.sh
```

Change the test data by editing `02-seed.sql`, not by adding migrations:
migrations also run on production.

### Opening the UI via 127.0.0.1

The UI and the API must use the same host name. The login cookie is
`SameSite=Lax`, so a page on `127.0.0.1` calling an API on `localhost` is
cross-site and the browser drops the cookie (login seems to work, then every
request is 401). Use <http://localhost:5173>, or if your browser opens the UI as
`127.0.0.1` (for example the VS Code integrated browser), start the UI with:

```sh
VITE_API_URL=http://127.0.0.1:24001 docker compose up -d disc-golf-ui
```

The mail service starts with a placeholder Brevo API key, so it cannot send
email. To test sending, set `BREVO_API_KEY` in `.env` to a development key.
Email endpoints can trigger external sends when a valid key is configured.

To stop the apps, run `docker compose down`. The database volume is retained.
To discard the local database and start fresh, run `docker compose down -v`.

The compose stack is the runtime baseline. The Dev Container will be added on
top of it in a later step.

## Metrics

Spring Boot Actuator serves `/actuator/health` and `/actuator/prometheus` (JVM, HTTP
requests, connection pool) on a separate management port `25081`, bound to
`127.0.0.1`. It is not reachable through the app port `25001` or the API gateway.
On the VPS the monitoring agent scrapes it locally:

```sh
curl -s localhost:25081/actuator/prometheus
```
