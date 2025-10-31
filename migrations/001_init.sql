-- GoNAS v1.0 schema

-- users
CREATE TABLE IF NOT EXISTS users (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  username TEXT NOT NULL UNIQUE,
  password_hash TEXT NOT NULL,
  is_admin INTEGER NOT NULL DEFAULT 0
);

-- storage pools
CREATE TABLE IF NOT EXISTS storage_pools (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  name TEXT NOT NULL,
  path_on_disk TEXT NOT NULL,
  created_at DATETIME DEFAULT CURRENT_TIMESTAMP
);

-- shared folders
CREATE TABLE IF NOT EXISTS shared_folders (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  pool_id INTEGER NOT NULL REFERENCES storage_pools(id),
  name TEXT NOT NULL,
  relative_path TEXT NOT NULL,
  created_at DATETIME DEFAULT CURRENT_TIMESTAMP
);

-- permissions
CREATE TABLE IF NOT EXISTS permissions (
  user_id INTEGER NOT NULL REFERENCES users(id),
  share_id INTEGER NOT NULL REFERENCES shared_folders(id),
  permission_level TEXT NOT NULL CHECK(permission_level IN ('read','readwrite')),
  PRIMARY KEY(user_id, share_id)
);

-- groups: logical collections of users that can be granted permissions as a unit
CREATE TABLE IF NOT EXISTS groups (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  name TEXT NOT NULL UNIQUE,
  description TEXT
);

-- group_members: map users to groups
CREATE TABLE IF NOT EXISTS group_members (
  group_id INTEGER NOT NULL REFERENCES groups(id),
  user_id INTEGER NOT NULL REFERENCES users(id),
  PRIMARY KEY(group_id, user_id)
);

-- group_permissions: allow assigning permissions to a group for a shared folder
CREATE TABLE IF NOT EXISTS group_permissions (
  group_id INTEGER NOT NULL REFERENCES groups(id),
  share_id INTEGER NOT NULL REFERENCES shared_folders(id),
  permission_level TEXT NOT NULL CHECK(permission_level IN ('read','readwrite')),
  PRIMARY KEY(group_id, share_id)
);

-- nfs_shares: track NFS export configurations
CREATE TABLE IF NOT EXISTS nfs_shares (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  share_id INTEGER NOT NULL REFERENCES shared_folders(id) ON DELETE CASCADE,
  enabled INTEGER NOT NULL DEFAULT 1,
  client_spec TEXT NOT NULL DEFAULT '*',
  options TEXT NOT NULL DEFAULT 'rw,sync,no_subtree_check',
  created_at DATETIME DEFAULT CURRENT_TIMESTAMP
);

-- smb_shares: track Samba/CIFS share configurations
CREATE TABLE IF NOT EXISTS smb_shares (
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

-- sessions: track user sessions for authentication
CREATE TABLE IF NOT EXISTS sessions (
  id TEXT PRIMARY KEY,
  user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
  expires_at DATETIME NOT NULL
);
