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
| disc-golf-service | Spring Boot 3.4.4, Gradle Kotlin DSL (no wrapper, `gradle*` in .gitignore), Java 21 | 25001 | Owns the Flyway migrations for the whole DB |
| disc-golf-ui | React 19, Vite, TypeScript | Vite dev | `.env.local` -> `VITE_API_URL=http://localhost:24001` |
| DB | MariaDB | 3306 | Profiles: dev = shared remote test DB, prod = localhost on the VPS |

## Target architecture
One backend (events + auth + mail), React UI, MariaDB, reverse proxy (nginx/Caddy). The gateway and mail (.NET) get
absorbed step by step after a working baseline. Backend target is Java 25, staying on Spring Boot for now (D3).

## Next steps
1. DONE: 5 repos cloned side by side.
2. `compose.yaml` in disc-golf-service: MariaDB 11.4 + 4 services + UI, current code unchanged, built in Docker (D5, D6).
   Goal: all apps open in the browser. Expected problems are listed under Known issues.
3. `.devcontainer/` on top of the same compose file.
4. Smoke tests (Testcontainers) for the existing endpoints.
5. Simplify the backend incrementally (mail -> gateway -> auth).
6. CI (GitHub Actions), cheap dev/test environment, DB backups, VPS upgrade and deployment.

## Known issues (non-security)
- The Flyway migrations don't match the code: `events.tournamentDateStart/End` and `user_event.active` are missing, and
  `user_event.event_id` is INT while `events.id` is CHAR(36). Compare with the prod schema before any prod change.
- disc-golf-service `UserService` calls auth on the hard-coded `localhost:25003`, but auth runs on 24003.
- Backend services call each other on `localhost:<port>`. In compose each runs in its own container, so they need
  configurable hosts (env vars) or host networking.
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
