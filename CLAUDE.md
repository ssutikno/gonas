# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this is

GoNAS is a self-hosted NAS (Network-Attached Storage) management web app. A single Go binary serves a JSON API plus a static HTML/CSS/vanilla-JS frontend, backed by SQLite, and manages NFS/Samba shares on the host Linux system. Backend uses only the Go standard library (`net/http`, `database/sql`) — no web framework. See `prd.md` for the full product spec (more authoritative/current than `README.md`, which describes an earlier skeleton stage).

## Commands

```bash
go run .                 # dev server (also: make dev)
go build -o gonas .      # production build
make build                # versioned build with ldflags (binary in dist/gonas-installer/bin/)
make package              # build + tarball/zip installer package
go test -v ./...          # run all tests (also: make test)
go test -run TestName -v  # run a single test
go vet ./...
```

Database setup (required before first run, or `data/gonas.db` won't exist):
```bash
go run ./cmd/initdb -db data/gonas.db -migration migrations/001_init.sql
```

Generate/apply system NFS+Samba config from the DB:
```bash
go run ./cmd/genconfig -db data/gonas.db          # preview only
sudo go run ./cmd/genconfig -db data/gonas.db -apply
sudo exportfs -ra && sudo systemctl restart smbd nmbd   # reload services after apply
```

`go-sqlite3` requires CGO — `CGO_ENABLED=1` (the default) and a C toolchain must be available to build.

## Architecture

**Single `main` package at repo root.** All HTTP handlers (`auth_handlers.go`, `groups_handlers.go`, `shares_handlers.go`, `system_handlers.go`, `main.go`) live in one flat package and share state through the `internal/db` package — there's no per-feature subpackage boundary. When adding an endpoint, add a `handleX` function in the appropriately-named `*_handlers.go` file and register the route in `main()` in `main.go`.

**`internal/db/db.go`** is the single data-access layer: all models (`User`, `Group`, `StoragePool`, `SharedFolder`, `Permission`, `Session`, `NFSShare`, `SMBShare`) and their CRUD functions live here. Handlers call into `db.*` functions directly rather than building queries themselves.

**Two code paths generate system config from the same DB tables** (`nfs_shares`, `smb_shares`):
- `system_sync.go` — in-process generation/apply, triggered via the `/api/v1/system/sync` HTTP endpoint (live "apply changes from the web UI" flow).
- `cmd/genconfig/main.go` — standalone CLI tool doing the same generation, for offline/manual use.
Both write to `/etc/exports.d/gonas.exports` and `/etc/samba/smb.conf.d/gonas.conf`, then expect `exportfs -ra` / `smbd`+`nmbd` restart to take effect. Keep the templates/logic between these two in sync if you change the generated config format.

**Startup does live host provisioning.** `initializeSystemConfiguration()` in `main.go` runs on every server start (best-effort, logs warnings but doesn't fail hard): installs `nfs-kernel-server`/`samba` via `apt-get`, creates Linux system users (`admin`, `john`, `jane`, `media_user` — hardcoded password `admin123`), creates `/etc/exports.d` and `/etc/samba/smb.conf.d`, edits `/etc/samba/smb.conf` to add an `include` line, and enables/starts `nfs-kernel-server`/`smbd`/`nmbd` via `systemctl`. This means running the app outside a real Linux host with sudo (e.g. in CI/sandboxes) will produce expected warnings — that's normal, not a bug to "fix" reflexively.

**Auth model:** bcrypt-hashed passwords (`golang.org/x/crypto/bcrypt`), session token stored in DB (`db.CreateSession`/sessions table) and set as the `gonas_session` HttpOnly cookie. `Secure: false` is currently hardcoded on the cookie — must be `true` for any real HTTPS deployment.

**Data model** (`migrations/001_init.sql`): `users` → `storage_pools` → `shared_folders` → `permissions` (user-level) and `groups`/`group_members`/`group_permissions` (group-level access to shared folders) → `nfs_shares`/`smb_shares` (one-to-one extension of a `shared_folder` into a network export).

**Tests** (`handlers_test.go`, `database_test.go`) spin up a throwaway SQLite file (`http_test_gonas.db`, `test_gonas.db`) and manually `CREATE TABLE` the schema needed for that test file rather than running the real migration — when adding tests for new tables, add the `CREATE TABLE` statement in the relevant test's setup function.

The many root-level `*.sh` scripts (`comprehensive_*_test.sh`, `remote_client_test.sh`, `install.sh`, `build_package.sh`, etc.) are manual/integration test and packaging scripts that exercise a running instance over HTTP/SSH — they are not run by `go test` or CI.
