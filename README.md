# GoNAS (minimal project skeleton)

This repository contains a minimal skeleton for the GoNAS project.

What was added:
- `main.go` — a tiny HTTP server that serves `./web` and provides `/api/v1/health`.
- `web/` — static frontend assets (index, app.js, styles).
- `migrations/001_init.sql` — SQL schema for v1.0 (users, storage_pools, shared_folders, permissions, groups, nfs_shares, smb_shares).
- `cmd/initdb/main.go` — small Go program to initialize `data/gonas.db` using the migration file.
- `cmd/genconfig/main.go` — tool to generate NFS exports and Samba config from database.
- `internal/db/` — database helper package with CRUD operations for groups, NFS shares, and SMB shares.
- `data/` — directory where `gonas.db` will be created.
- `go.mod` — module file declaring the sqlite3 dependency for the init helper.

Quick start

1. Initialize the database:

```bash
# from repository root
go run ./cmd/initdb -db data/gonas.db -migration migrations/001_init.sql
```

2. Run the minimal server:

```bash
go run .
# or build: go build -o gonas && ./gonas
```

3. Open http://localhost:8080 in your browser.

4. Generate NFS/SMB config files (optional):

```bash
# Preview generated configs
go run ./cmd/genconfig -db data/gonas.db

# Apply to system (requires sudo/root)
sudo go run ./cmd/genconfig -db data/gonas.db -apply

# Reload services after applying
sudo exportfs -ra                      # NFS
sudo systemctl restart smbd nmbd       # Samba
```

Notes
- The `initdb` tool uses `github.com/mattn/go-sqlite3` which requires CGO. If you need a pure-Go SQLite driver, we can switch to one (e.g., modernc.org/sqlite).
- The server is intentionally minimal. Next steps: implement authentication, user endpoints, and file operations.

Group support
- The initial migration now includes `groups`, `group_members`, and `group_permissions` tables so you can grant access to groups instead of (or in addition to) individual users.

NFS & SMB share management
- The migration includes `nfs_shares` and `smb_shares` tables to track export/share configurations.
- Use the web UI to create NFS and SMB shares for your shared folders.
- Run `cmd/genconfig` to generate `/etc/exports.d/gonas.exports` and `/etc/samba/smb.conf.d/gonas.conf` from the database.
- The tool can preview configs or apply them directly (requires root/sudo).
- After applying, reload NFS (`sudo exportfs -ra`) and Samba (`sudo systemctl restart smbd nmbd`).

API endpoints (examples)
- Groups: `GET/POST /api/v1/groups`, `GET/POST/DELETE /api/v1/groups/{id}/members`
- NFS shares: `GET/POST /api/v1/nfs`, `PUT/DELETE /api/v1/nfs/{id}`
- SMB shares: `GET/POST /api/v1/smb`, `PUT/DELETE /api/v1/smb/{id}`

Suggested next steps
- Create admin UI to manage Groups and assign users to groups.
- Allow permissions to be set for both users and groups (group permissions apply to all members).
- Implement APIs for group creation, membership management, and permission assignment.
