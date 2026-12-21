# Disc Golf: project plan

Decisions with their reasons are in [DECISIONS.md](DECISIONS.md). This file is the current plan and state.
Security findings are not tracked here (public repo): they're kept privately until fixed.

## Repos and layout
All 5 repos are cloned side by side in one parent folder (e.g. `~/code/disc-golf/`):
`axion-api-gateway`, `axion-auth-service`, `axion-mail-service`, `disc-golf-service` (main repo, see D4), `disc-golf-ui`.

| Component | Stack | Port | Notes |
|---|---|---|---|
| axion-api-gateway | Java, Javalin 6.6.0, Maven (mvnw) | 24001 | Routes `/api/<service>/...`, session in `/api/current-session` |
| axion-auth-service | Spring Boot 3.5.7, Maven (no wrapper) | 24003 | Uses the same DB (users) |
| axion-mail-service | .NET 8, Brevo API | 24004 | `Brevo:ApiKey` from user secrets or env |
| disc-golf-service | Spring Boot 3.5.16, Gradle Kotlin DSL (no wrapper, `gradle*` in .gitignore), Java 21 | 25001 | Owns the Flyway migrations for the whole DB |
| disc-golf-ui | React 19, Vite, TypeScript | Vite dev | `.env.local` -> `VITE_API_URL=http://localhost:24001` |
| DB | MariaDB | 3306 | Profiles: dev = shared remote test DB, prod = localhost on the VPS |

## Target architecture
One backend (events + auth + mail), React UI, MariaDB, reverse proxy (nginx/Caddy). The gateway and mail (.NET) get
absorbed step by step after a working baseline. Backend target is Java 25, staying on Spring Boot for now (D3).

## Next steps
1. DONE: 5 repos cloned side by side.
2. DONE: `compose.yaml` in disc-golf-service: MariaDB 11.8 + 4 services + UI (D5-D9). All 6 containers run. The local
   schema comes from a prod snapshot (D9), test data from `02-seed.sql` (D10). Verified 2026-12-03: events in every
   status, admin login with admin UI (users, export/import, edit/delete, add). Not yet tested: sign-up and password
   reset (mail uses a placeholder key, so no real emails).
3. DONE: CI and versioned releases (D12). Each repo builds and tests on PRs; a `vX.Y.Z` tag publishes a GitHub
   release. v1.0.0 (= prod code + the export fix) runs on prod since 2026-12-08.
4. DONE: deployment with `deploy.sh` from [Axion-scripts](https://github.com/Mickss/Axion-scripts) (D13). All apps
   run as systemd services (they survive a reboot), secrets are in root-only env files, one command deploys a
   release with a health check and automatic rollback. Migrated and DB password rotated on 2026-12-08.
5. NEXT: zero-downtime deployment. Today a deploy restarts the service: the gateway is down ~15 s, auth and
   disc-golf-service ~30-60 s, the UI ~0 s. Sketch (to decide):
   - Blue/green per service on the same VPS: start the new version on a second port, wait until it's ready, switch
     traffic (nginx upstream in front of the gateway; for the services behind the gateway, an internal upstream or
     a gateway config the switch can change), then stop the old one after in-flight requests finish.
   - Needed in the apps: a readiness endpoint (Spring Boot Actuator health), graceful shutdown
     (`server.shutdown=graceful`), no in-memory sessions (check the gateway's session handling), schedulers that
     don't run twice while both versions are up (`EventReminderScheduler` would send duplicate emails), and DB
     migrations that the old version tolerates (expand, then contract in a later release).
   - Enough RAM for two JVMs during the switch (the VPS has 7.6 GB).
6. NEXT: deploy from a UI, without ssh. Options (to decide):
   - A) GitHub Actions `workflow_dispatch` in Axion-scripts: pick the app and version in the GitHub web/mobile UI,
     a required approval (GitHub environment), then the job runs `deploy.sh` over ssh with a key that
     `authorized_keys` restricts to `deploy.sh` only. Needs the VPS owner's consent for CI access.
   - B) Pull-based: a systemd timer on the VPS reads the desired versions from a file in a repo and runs `deploy.sh`;
     "deploying" means merging a PR that changes the file. No inbound access from CI.
   - C) A self-hosted panel (Coolify, Dokploy, CapRover): a full UI, but needs Docker and changes how apps run.
   - Not an option: a deploy button inside the Disc Golf app itself (the app would get rights to replace itself).
7. Prod operations: OS upgrade (Ubuntu 25.10 is EOL), delete the migration backups after a stable week, and DB backups:
   - DONE (2026-12-21): manual `deploy.sh backup-db` in Axion-scripts (`mariadb-dump --single-transaction`,
     completeness check, rotation, `deploy.sh backups` to list). Used before the V07 deploy on prod.
   - NEXT: run `backup-db` automatically (systemd timer, e.g. daily) and copy the backups off the VPS (today they
     sit on the same server as the database, so they don't survive losing the VPS).
   - NEXT: test restores regularly (e.g. monthly and after changing the backup script): restore the newest prod
     backup into a throwaway MariaDB (a local container, not prod), check that it loads without errors, that Flyway
     validates it, and that row counts of the main tables match prod; record the date and result. Automate it
     later (a `restore-test` command or a scheduled job) and alert when the newest backup is too old or the test
     fails. A backup that was never restored is not known to work.
8. `.devcontainer/` on top of the same compose file.
9. Smoke tests (Testcontainers) for the existing endpoints.
10. Simplify the backend incrementally (mail -> gateway -> auth).
11. DONE (2026-12-10): cheap test VPS (1 vCPU, 1 GB RAM, 10 GB SSD, IPv6-only + Cloudflare Quick Tunnel) running the
    full current stack via `deploy.sh` with low-RAM JVM/.NET/MariaDB overrides, nginx `/api/` proxy, and local seed
    data (`01-prod-schema.sql` + `02-seed.sql`). Follow-up: make the `disc-golf-ui` release zip environment-agnostic
    (switch `.env.prod` to relative `/api` once prod's nginx `/api/` proxy is verified, or load the API URL at runtime)
    so test/staging deploys don't need a post-deploy `sed` rewrite of `https://app.disc-golf.pl/api` in `assets/*.js`.
12. Later: new production VPS when outgrowing or moving off the current shared VPS.

## Ideas to discuss later
- Production monitoring and log access (idea from Tomasz, 2026-12-03). Today, diagnosing prod means ssh to the VPS
  and reading logs by hand; the Excel export bug was seen on prod but was only diagnosed locally. Goal: browse and
  search logs from all services in one place, plus metrics and alerts (errors, 5xx, service down). Candidate: Grafana
  stack (Loki for logs, Prometheus for metrics via Spring Boot Actuator/Micrometer), self-hosted or Grafana Cloud free
  tier. To decide: hosting vs VPS resources, retention, who gets access, no personal data or tokens in logs.
  Fits after the prod operations step (7).
- Remove the local schema snapshot (discussed 2026-12-04, postponed by Tomasz; the snapshot from D9 stays for now).
  Plan: fix V01/V03 to match prod, back up prod's `flyway_schema_history`, run `flyway repair` on prod **before**
  deploying the changed files, then drop `01-prod-schema.sql` so Flyway builds the local DB. The seed then also goes
  through Flyway from a local-only location (`SPRING_FLYWAY_LOCATIONS=classpath:db/migration,filesystem:/seed` in
  compose, not in the JAR). Keep Flyway (Liquibase brings nothing for a single MariaDB). Needs prod backups first.

## Known issues (non-security)
- The Flyway migrations V01-V06 don't reproduce prod (compared 2026-12-03 with `SHOW CREATE TABLE` and prod's
  `flyway_schema_history`, MariaDB 11.8). The code matches prod; the migrations don't. Worked around locally (D9).
  - `events.id` is `INT AUTO_INCREMENT` on prod (the code INSERTs without an id), but V01 creates `CHAR(36)`, so V04's
    FK fails on an empty DB.
  - `events` on prod has `tournamentDateStart/End` and no `tournamentDate`; V01 has only `tournamentDate`.
  - `events.capacity` is `VARCHAR(255)` on prod, V03 says `INT` (a no-op on prod because of `IF NOT EXISTS`).
  - `users`, `user_event` and `password_reset_tokens` match V02, V04 and V06. Prod also has `events_backup` (manual, unused
    by code), intentionally left out of the local snapshot.
  - Prod's history has V01-V06 with the same checksums as the files (V01 -1221001781, V02 -842185533, V03 87479395,
    V04 -1400793877, V05 483853263, V06 2097262826), so editing them breaks prod's Flyway validation.
  - `user_event.active` doesn't exist anywhere; the only code using it (`deactivateUserEvents`) is never called.
  - Flyway (Spring Boot 3.4.4) warns that MariaDB 11.8 is newer than it has been tested with (max 11.2). Works.
- `axion-auth-service` also needs `EMAIL_SERVICE_URL` and `FRONTEND_URL`; compose supplies local values.
- Fixed for compose (D8): hard-coded `localhost` hosts between services (incl. the gateway's session check in
  `UserSession`) and the wrong auth port (25003 -> 24003).
- The login cookie has no explicit `SameSite` (browser default `Lax`), so the UI and API must use the same host name
  (`localhost` vs `127.0.0.1` counts as cross-site). Compose takes `VITE_API_URL` to match; see README.
- `EventReminderScheduler` ignores `events.reminder_enabled`: it sends whenever `reminder_datetime` has passed.
- Fixed 2026-12-03: export to Excel failed (NPE) for any event without `capacity`; prod had the same bug (confirmed by
  Tomasz, export failures seen on prod). Covered by `DiscGolfDataServiceTest`.
- The `disc-golf-ui` release zip (`npm run build:prod`) bakes `VITE_API_URL=https://app.disc-golf.pl` (`.env.prod`)
  into `assets/*.js` at build time. Deploying that zip to a test/staging server makes the UI call the production API
  unless `https://app.disc-golf.pl/api` is replaced with `/api` in the deployed `assets/*.js` after every UI deploy
  (with nginx proxying `/api/` -> `127.0.0.1:24001/api/`).
- The UI sends Google Analytics (prod property) from local dev too, mixing local traffic into prod statistics.
- No tests: 1 test in disc-golf-service, 0 in auth, gateway and mail.

## Ways of working (onboarding)
- Machine: the same generic setup for every project (WSL2 + Ubuntu + Docker Engine + git + gh + VS Code with the WSL and Dev
  Containers extensions). Rebuildable in ~30-40 min.
- Repo: everything project-specific: `.devcontainer/`, `compose.yaml`, Dockerfiles, `.env.example` (no secrets),
  Makefile (or just), README, CI, DB migrations, backup scripts.
- A) Dev Container (Tomasz and the programming colleague), B) plain `docker compose up` (non-technical tester; later
  pre-built images in GHCR), C) native (documented, no guarantees).
- Multi-arch images (macOS ARM colleagues). Optional: Codespaces as a zero-install fallback.
- Open question: does the colleague use Windows? (decides make vs just)
- Git: the assistant asks Tomasz before every commit and push (no silent commits). Changes go through draft PRs.
