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

## 2026-12-03 D7: Keep local compose isolated from shared and production databases
- **Decision:** Compose always starts its own MariaDB and does not activate Spring `dev`/`prod` profiles.
- **Why:** The dev profile points to a shared remote DB and Flyway is enabled; starting the app could change that DB.
  The local DB is disposable and makes migration failures visible without affecting other environments.
- **Consequences:** The local schema starts empty. The mail service uses a placeholder Brevo key and cannot send email
  unless a developer explicitly supplies a development key in the untracked `.env`.

## 2026-12-03 D8: Configure inter-service hosts for Docker DNS
- **Decision:** Compose passes internal service hostnames; the gateway supports per-service `*_HOST` environment
  overrides, and disc-golf-service gets its auth URL from `AUTH_SERVICE_URL`.
- **Why:** `localhost` inside a container refers to that container, not sibling services. Host networking would be
  less portable and is unnecessary.
- **Consequences:** Existing defaults remain `localhost` for native runs. The auth URL default is corrected to port
  24003. The auth request token is no longer written to the application log. Compose sets a development-only
  `DEV_UI_ORIGIN` so the integrated browser's `127.0.0.1` origin works without changing normal CORS configuration.

## 2026-12-03 D9: Build the local DB from a prod schema snapshot, not from V01-V06
- **Context:** Prod's `flyway_schema_history` has V01-V06 applied with exactly the checksums of the current files, but
  the files don't reproduce prod: V01 creates `events.id CHAR(36)` (prod: `INT AUTO_INCREMENT`, which the code relies
  on) and `tournamentDate` (prod: `tournamentDateStart/End`); V03 declares `capacity INT` (prod: `VARCHAR`). On an
  empty DB, V04 fails on its FK. The prod tables were most likely created by hand before Flyway was added.
- **Decision:** Leave V01-V06 and prod untouched. Local MariaDB runs `docker/mariadb/init/01-prod-schema.sql` on
  first start: prod's DDL (events, users, user_event, password_reset_tokens) plus `flyway_schema_history` rows for
  V01-V06 with prod's checksums. Flyway validates them and applies only V07+. Local MariaDB is 11.8, same as prod.
- **Why:** Editing an applied migration changes its checksum and prod would fail Flyway validation on next deploy.
  A new V07 can't help a fresh DB because V04 fails first. Fixing V01/V03 plus repairing prod's checksums is cleaner,
  but needs a write on prod, which has no backups yet.
- **Consequences:** New schema changes go into new migrations (V07+) as usual; never edit the snapshot for them.
  The snapshot is the app schema, not a full copy of prod: `events_backup` (a manual copy on prod) is intentionally
  omitted because no code or migration references it and its DDL was not captured. Future Testcontainers tests must
  load the same snapshot.
  Revisit (fix V01/V03 + `flyway repair` on prod) once prod has backups.

## 2026-12-03 D10: Local test data is fake, committed, and loaded by a script (no prod data)
- **Context:** The local stack needs data to be usable: events in every registration status and accounts for each
  role. Options were a prod export, scraping the public prod API, generated data, or an in-app "generate" button.
- **Decision:** `docker/mariadb/init/02-seed.sql` holds fake data (users `@example.test`, events with dates relative
  to today, registrations). MariaDB loads it automatically on a fresh volume (after the schema snapshot), and
  `scripts/seed-local.sh` wipes and reloads it in the running local container. Accounts: `admin@example.test` /
  `admin123` (ADMIN), `player1..3@example.test` / `player123` (PLAYER), stored as jBCrypt `$2a$` hashes.
- **Why:** A prod export holds personal data (real emails, password hashes): it must not go to a public repo and
  shouldn't be on dev machines (GDPR). Public prod events go stale and give no accounts. An in-app button or a seed
  migration would ship in the prod build (one misconfiguration from wiping or polluting prod). Fake data committed
  as SQL is reviewable, reproducible, and identical for every developer.
- **Consequences:** Test data changes go into `02-seed.sql`, never into migrations. The script only reaches the
  compose `mariadb` container, with that container's own credentials. Future Testcontainers tests can reuse the file.
  The local passwords are public by design and must never be used anywhere else.

## 2026-12-04 D11: Windows setup guide lives in the repo (WSL first, Docker Desktop as an option)
- **Context:** New contributors on Windows may never have used WSL. The README assumed Docker was already installed.
- **Decision:** `docs/SETUP-WSL.md` describes the first-time setup: Option A WSL2 + Docker Engine (the standard, D1)
  and Option B Docker Desktop (for just running the app). The README links to it; personal machine tweaks (passwordless
  sudo, hardened `wsl.conf`) stay out of it. `.gitattributes` forces LF for `*.sh` so scripts work from Windows clones.
- **Why:** Versioned with the code, so it's updated in the same PR when the setup changes; the README stays short and
  OS-agnostic. Docker Desktop is the quickest path for someone who only wants to click around.
- **Consequences:** Changes to ports, accounts or the run commands must update the guide too. Once the Dev Container
  exists, the guide gets a section for it.

## 2026-12-04 D12: CI with GitHub Actions and versioned GitHub releases; deployment stays manual for now
- **Context:** Releases were built on a laptop and copied to the VPS with WinSCP, without versions (old jars renamed
  `-old`). The VPS belongs to a friend, so changes there must be careful and visible.
- **Decision:** Each of the 5 repos has `.github/workflows/ci.yml`: build and tests on every PR and push to
  master/main; a `vX.Y.Z` tag also creates a GitHub release with a versioned file (`<repo>-X.Y.Z.jar`, or `.zip` for
  mail and UI) and `SHA256SUMS`. Repos are versioned separately, all starting at v1.0.0. Only the release job can
  write to the repo; CI holds no server credentials. Tomasz deploys by hand from the release; the assistant has no
  server access and asks before every commit, push and tag.
- **Why:** Reproducible builds from a known commit, a version in every file name, and an easy rollback (the previous
  release stays downloadable), with zero risk to the server. Automatic deployment can come later, once the manual
  process with systemd and `deploy.sh` is boring.
- **Consequences:** A tag must point at a commit that already contains the workflow. The jar's internal version is
  still `0.0.1-SNAPSHOT`; only the release file name carries the version. JDK 21 in CI matches the server. The
  gateway's older `maven-publish.yml` (snapshot to GitHub Packages) is left as is.

## 2026-12-08 D13: Deploy with `deploy.sh` and systemd; secrets in root-only env files
- **Context:** After D12 releases were still installed by hand: Java apps started with `nohup` (gone after a reboot),
  the DB password typed on the command line (kept in shell history), the mail API key in a world-readable unit file,
  and two conflicting mail units. The first manual deploy of v1.0.0 took long and was error-prone.
- **Decision:** `deploy/deploy.sh` in the separate [Axion-scripts](https://github.com/Mickss/Axion-scripts) repo
  deploys one app at a time: `deploy <app> <version>` downloads the GitHub release, checks `SHA256SUMS`, switches a
  `current/<app>` symlink to `releases/<app>-<version>/`, restarts the systemd service, checks that it listens on
  its port and stays up, and rolls back to the previous version on failure. Every app runs as a systemd unit
  rendered from a template in that repo. Secrets live only in `/etc/disc-golf/*.env` (root, 600), read through
  `EnvironmentFile`. Every deploy is logged to `deploy-history.log`. Tomasz runs the script over ssh.
- **Why:** One repeatable command with a rollback, no secrets in git, unit files, process arguments or shell history,
  and apps that start after a reboot. Bash and systemd are already on the VPS; nothing new to install or run.
- **Consequences:** A deploy still means a short downtime per service (restart in place); zero-downtime and
  deploying from a UI are the next steps in PLAN.md. Rollback needs a previous version on the server, so it works
  from the second deploy of each app. Changes to unit templates need `install-unit` on the server.
