# Decision log

Short, dated entries. Newest at the bottom. Never edit an old entry: add a new one that supersedes it.
Format: **Decision**, **Why**, **Consequences / follow-ups**.

## 2026-12-03 D1: Dev Containers on WSL2 with Docker Engine
- **Decision:** Development happens in Dev Containers on WSL2 (Ubuntu) with Docker Engine, not Docker Desktop.
- **Why:** The same generic machine setup works for every project, and everything project-specific lives in the repo.
- **Consequences:** The repo must contain `.devcontainer/`, `compose.yaml`, `.env.example` and a README.

## 2026-12-03 D2: No monorepo for now, 5 separate repos (supersedes the earlier monorepo idea)
- **Decision:** Keep working in the 5 existing repos (`axion-api-gateway`, `axion-auth-service`, `axion-mail-service`,
  `disc-golf-service`, `disc-golf-ui`), cloned side by side in one parent folder.
- **Why:** A monorepo was built as an experiment (full history via `git-filter-repo`, tree identical to the originals) but
  isn't needed yet, and the original repos stay active. The experiment is kept locally as `disc-golf-monorepo-DEPRECATED`.
- **Consequences:** Cross-repo changes need several PRs. The repos can be merged later by re-running the import.

## 2026-12-03 D3: Stay on Spring Boot, no framework migration yet
- **Decision:** Keep Spring Boot in `axion-auth-service` and `disc-golf-service` and Javalin in the gateway. Revisit later
  (Javalin 7 vs Mu-server 2 is still open).
- **Why:** The backend has 1 test in total. Spring usage is shallow (web + jdbc, about 10 annotation types), so migrating
  later is cheap but risky without tests. Changing the architecture and the framework at the same time would blur the cause of bugs.
- **Consequences:** Before any migration: a working local baseline (compose) plus smoke tests. New or absorbed code goes
  into plain classes with a thin Spring adapter. If the motive is VPS RAM, measure it first. Unifying the Boot versions
  (auth 3.5.7, disc-golf-service 3.4.4) is a separate small step.

## 2026-12-03 D4: disc-golf-service is the main repo
- **Decision:** `disc-golf-service` holds the shared things: DB migrations (already here), dev environment
  (`.devcontainer/`, `compose.yaml`), docs (`docs/PLAN.md`, this log).
- **Why:** It already owns the Flyway migrations for the whole database, which the auth service also uses. It is the
  natural target for the planned single backend, and it avoids a 6th repo.
- **Consequences:** `compose.yaml` refers to sibling repos via `../<repo>`, so all repos must be cloned next to each
  other (documented in the README). Security findings are NOT written here because the repo is public. They are kept
  in a private note outside the repo until fixed.

## 2026-12-03 D5: Local run uses a local MariaDB, not the shared test DB
- **Decision:** For local runs, start MariaDB 11.4 in compose and let Flyway create the schema. Don't point local
  runs at the remote test DB (`frog03.mikr.us`).
- **Why:** `spring.flyway.enabled=true`, so a local run would apply migrations to the shared DB. The DB credentials
  are only in env vars we don't have. A local DB is reproducible and disposable.
- **Consequences:** Gaps between the migrations and the code (see PLAN.md, Known issues) show up immediately on a
  fresh DB, which is useful. Test data must come from a seed script or a sanitized dump.

## 2026-12-03 D6: Compose first, then Dev Container
- **Decision:** First make all apps run with `docker compose up` and open in the browser. Then add `.devcontainer/` on
  top of the same compose file.
- **Why:** Running the apps is what compose does. The Dev Container only wraps the editor and tools around it. Compose
  alone covers working mode B (tester, no IDE) and finds the runtime problems (DB, ports, config) early.
- **Consequences:** No JDK, Node or .NET needed on the WSL host: services build in multi-stage Dockerfiles. The Windows
  browser reaches the containers through WSL2 localhost forwarding (interop=false doesn't block that direction).
