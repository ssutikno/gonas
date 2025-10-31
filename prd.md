# GoNAS — Product Requirements Document (PRD)

Version: 1.0  
Status: Draft  
Author: [Your Name / Team]  
Last updated: [Current Date]

## Table of Contents
1. [Introduction](#introduction)
2. [Target audience](#target-audience)
3. [Core features (user stories)](#core-features-user-stories)
   - [User management](#user-management)
   - [Group management](#group-management)
   - [Storage / pool management](#storage--pool-management)
   - [Folder & file management](#folder--file-management)
   - [NFS & SMB share management](#nfs--smb-share-management)
4. [Technical specifications & non-functional requirements](#technical-specifications--non-functional-requirements)
5. [System architecture (high-level)](#system-architecture-high-level)
6. [AI-assisted development plan](#ai-assisted-development-plan)

---

## Introduction

### Product overview
GoNAS is a lightweight, web-based Network Attached Storage (NAS) application. Its primary goal is to provide essential file sharing and user management services with minimal setup and resource consumption.

### Key differentiator
GoNAS is implemented using only the Go standard library for the backend (e.g., `net/http`, `html/template`) and plain HTML/CSS/vanilla JavaScript on the frontend. No third-party web frameworks or frontend frameworks are required. The result is a single portable binary with minimal runtime dependencies.

### Database
All application data (users, share configurations, permissions) will be stored in a single SQLite file: `data/gonas.db`. Access will be via Go's `database/sql` package and a SQLite driver.

## Target audience
- Home users — individuals who want to run a simple file server (Raspberry Pi, old laptop).
- Small offices (1–10 employees) — teams needing a low-maintenance central files share.
- Developers / hobbyists — people who value a small, auditable Go binary.

## Core features (user stories)
This section lists the v1.0 features as short user stories.

### User management
- As an Admin, I want to create the first admin account during initial setup.
- As an Admin, I want to log in to the web interface with secure session management.
- As an Admin, I want to create new users (username + password) with bcrypt hashing.
- As an Admin, I want to view a list of registered users with their roles.
- As an Admin, I want to update user information and admin privileges.
- As an Admin, I want to reset any user's password.
- As an Admin, I want to delete a user.
- As a User, I want to log in and access files I have permission to.
- As a User, I must be prevented from performing admin functions.
- As any User, I want to log out securely to end my session.

### Group management (new)
- As an Admin, I want to create named Groups (e.g., "engineering", "marketing").
- As an Admin, I want to add or remove users from Groups.
- As an Admin, I want to grant a Group Read or Read-Write access to a Shared Folder so I can manage permissions at scale.
- As an Admin, I want to revoke a Group's access to a Shared Folder.

### Storage & pool management
Note: v1.0 focuses on logical "Storage Pools" (existing directories), not low-level disk operations.

- As an Admin, I want to register one or more directories as Storage Pools (e.g., `/mnt/data1`).
- As an Admin, I want to list configured Storage Pools.
- As an Admin, I want to view total/used/free for the partition containing a Pool.
- As an Admin, I want to unregister a Pool without deleting its data.

### Folder & file management
- As an Admin, I want to create a Shared Folder inside a Storage Pool.
- As an Admin, I want to grant users Read or Read-Write access to a Shared Folder.
- As an Admin, I want to grant groups Read or Read-Write access to a Shared Folder.
- As an Admin, I want to view all permissions (user and group) for shared folders.
- As an Admin, I want to revoke a user's or group's access to a Shared Folder.
- As an Admin, I want to delete a Shared Folder (removes contents).
- As a User, I want to see the Shared Folders I can access.
- As a User, I want to browse files/folders within a Shared Folder.
- As a User, I want to download files or folders (folder → `.zip`).
- As a User with write access, I want to upload files and create subfolders.
- As a User with write access, I want to delete files/subfolders.

### NFS & SMB share management (new)
- As an Admin, I want to create NFS exports for Shared Folders so they can be mounted on Linux/Unix clients.
- As an Admin, I want to configure NFS client specifications (e.g., IP ranges) and mount options (e.g., rw, sync).
- As an Admin, I want to enable or disable NFS exports without deleting them.
- As an Admin, I want to create SMB/CIFS shares for Shared Folders so they can be accessed from Windows, macOS, and Linux.
- As an Admin, I want to configure SMB share options (browseable, read-only, guest access, valid users).
- As an Admin, I want to enable or disable SMB shares without deleting them.
- As an Admin, I want to generate and apply NFS exports and Samba config files to the system.

## Technical specifications & non-functional requirements

- Backend: Go (v1.21+)
- Web server: Go standard library `net/http` (routing via `http.ServeMux`).
- Templating: `html/template` for server-side pages.
- API: JSON-based RESTful endpoints under `/api/v1/...` consumed by frontend JS.
- Frontend: HTML5, CSS3, and vanilla ES6+ JavaScript.
- Database: SQLite 3 (`data/gonas.db`) via `database/sql` and a driver (e.g., `github.com/mattn/go-sqlite3`).

Security
- Passwords must be hashed with `golang.org/x/crypto/bcrypt`.
- Sessions: secure, HttpOnly cookies with session management.
- All filesystem access must be brokered by the backend and checked per-request against permissions.
- Authentication middleware: protect admin endpoints and validate user sessions.

Performance & deployment
- Memory footprint: aim for <100MB idle.
- Concurrent users: responsive for 5–10 concurrent users on low-spec hardware.
- Deployment: single Go binary + `web/` (static assets) + `data/` (database).

### System requirements for NFS & SMB

GoNAS relies on the host system's NFS and Samba services to provide network file sharing.

**NFS (Network File System)**
- Required packages:
  - Debian/Ubuntu: `nfs-kernel-server`
  - RHEL/CentOS/Fedora: `nfs-utils`
  - Arch Linux: `nfs-utils`

Installation:
```bash
# Debian/Ubuntu
sudo apt update
sudo apt install -y nfs-kernel-server

# RHEL/CentOS/Fedora
sudo dnf install -y nfs-utils

# Arch Linux
sudo pacman -S nfs-utils
```

Configuration:
- GoNAS generates exports in `/etc/exports.d/gonas.exports` (or custom path)
- Ensure `/etc/exports.d/` directory exists or the main `/etc/exports` file includes it
- After applying config: `sudo exportfs -ra` to reload exports
- Enable and start service: `sudo systemctl enable --now nfs-server`

**SMB/CIFS (Samba)**
- Required packages:
  - Debian/Ubuntu: `samba`
  - RHEL/CentOS/Fedora: `samba`
  - Arch Linux: `samba`

Installation:
```bash
# Debian/Ubuntu
sudo apt update
sudo apt install -y samba

# RHEL/CentOS/Fedora
sudo dnf install -y samba

# Arch Linux
sudo pacman -S samba
```

Configuration:
- GoNAS generates share config in `/etc/samba/smb.conf.d/gonas.conf` (or custom path)
- Ensure main `/etc/samba/smb.conf` includes: `include = /etc/samba/smb.conf.d/*.conf`
- Create Samba users: `sudo smbpasswd -a username` (must match system users)
- After applying config: `sudo systemctl restart smbd nmbd` to reload
- Enable and start services: `sudo systemctl enable --now smbd nmbd`

**Permissions & security**
- GoNAS config generation tool requires root/sudo to write system config files
- Shared folder paths must have appropriate filesystem permissions for NFS/SMB access
- Consider firewall rules:
  - NFS: ports 2049 (TCP/UDP), 111 (rpcbind)
  - SMB: ports 139, 445 (TCP), 137, 138 (UDP)

## System architecture (high-level)

Core components:
- Go binary `gonas` — serves static assets from `/web`, renders pages with `html/template`, and exposes a protected JSON API.
- Auth middleware — checks `gonas_session` cookie and enforces access controls.
- SQLite DB: `data/gonas.db` with the core tables described below.

Suggested data model (v1.0)
```sql
-- users
CREATE TABLE users (
	id INTEGER PRIMARY KEY AUTOINCREMENT,
	username TEXT NOT NULL UNIQUE,
	password_hash TEXT NOT NULL,
	is_admin INTEGER NOT NULL DEFAULT 0
);

-- storage pools
CREATE TABLE storage_pools (
	id INTEGER PRIMARY KEY AUTOINCREMENT,
	name TEXT NOT NULL,
	path_on_disk TEXT NOT NULL
);

-- shared folders
CREATE TABLE shared_folders (
	id INTEGER PRIMARY KEY AUTOINCREMENT,
	pool_id INTEGER NOT NULL REFERENCES storage_pools(id),
	name TEXT NOT NULL,
	relative_path TEXT NOT NULL
);

-- permissions
CREATE TABLE permissions (
	user_id INTEGER NOT NULL REFERENCES users(id),
	share_id INTEGER NOT NULL REFERENCES shared_folders(id),
	permission_level TEXT NOT NULL CHECK(permission_level IN ('read','readwrite')),
	PRIMARY KEY(user_id, share_id)
);

-- groups (v1.0 extension)
CREATE TABLE groups (
	id INTEGER PRIMARY KEY AUTOINCREMENT,
	name TEXT NOT NULL UNIQUE,
	description TEXT
);

CREATE TABLE group_members (
	group_id INTEGER NOT NULL REFERENCES groups(id),
	user_id INTEGER NOT NULL REFERENCES users(id),
	PRIMARY KEY(group_id, user_id)
);

CREATE TABLE group_permissions (
  group_id INTEGER NOT NULL REFERENCES groups(id),
  share_id INTEGER NOT NULL REFERENCES shared_folders(id),
  permission_level TEXT NOT NULL CHECK(permission_level IN ('read','readwrite')),
  PRIMARY KEY(group_id, share_id)
);

-- nfs_shares (NFS export configurations)
CREATE TABLE nfs_shares (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  share_id INTEGER NOT NULL REFERENCES shared_folders(id) ON DELETE CASCADE,
  enabled INTEGER NOT NULL DEFAULT 1,
  client_spec TEXT NOT NULL DEFAULT '*',
  options TEXT NOT NULL DEFAULT 'rw,sync,no_subtree_check',
  created_at DATETIME DEFAULT CURRENT_TIMESTAMP
);

-- smb_shares (Samba/CIFS share configurations)
CREATE TABLE smb_shares (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  share_id INTEGER NOT NULL REFERENCES shared_folders(id) ON DELETE CASCADE,
  enabled INTEGER NOT NULL DEFAULT 1,
  share_name TEXT NOT NULL UNIQUE,
  comment TEXT,
  browseable INTEGER NOT NULL DEFAULT 1,
  read_only INTEGER NOT NULL DEFAULT 0,
  guest_ok INTEGER NOT NULL DEFAULT 0,
  valid_users TEXT,
  created_at DATETIME DEFAULT CURRENT_TIMESTAMP
);
```Frontend behavior (high level):
- `web/app.js` handles login submission and stores session via cookie.
- Dashboard fetches `/api/v1/shared_folders` and displays accessible shares.
- File navigation uses API endpoints to list, download, upload, create folders, and delete items.

