package db

import (
    "database/sql"
    "fmt"
    "time"

    _ "github.com/mattn/go-sqlite3"
    "golang.org/x/crypto/bcrypt"
)

var Conn *sql.DB

type Group struct {
    ID          int64  `json:"id"`
    Name        string `json:"name"`
    Description string `json:"description"`
}

type User struct {
    ID           int64  `json:"id"`
    Username     string `json:"username"`
    PasswordHash string `json:"-"` // Don't include in JSON responses
    IsAdmin      bool   `json:"is_admin"`
    CreatedAt    string `json:"created_at"`
}

type StoragePool struct {
    ID         int64  `json:"id"`
    Name       string `json:"name"`
    PathOnDisk string `json:"path_on_disk"`
    CreatedAt  string `json:"created_at"`
}

type SharedFolder struct {
    ID           int64  `json:"id"`
    PoolID       int64  `json:"pool_id"`
    Name         string `json:"name"`
    RelativePath string `json:"relative_path"`
    CreatedAt    string `json:"created_at"`
}

type Permission struct {
    UserID          int64  `json:"user_id"`
    ShareID         int64  `json:"share_id"`
    PermissionLevel string `json:"permission_level"`
}

type Session struct {
    ID        string    `json:"id"`
    UserID    int64     `json:"user_id"`
    CreatedAt time.Time `json:"created_at"`
    ExpiresAt time.Time `json:"expires_at"`
}

type NFSShare struct {
    ID         int64  `json:"id"`
    ShareID    int64  `json:"share_id"`
    Enabled    bool   `json:"enabled"`
    ClientSpec string `json:"client_spec"`
    Options    string `json:"options"`
}

type SMBShare struct {
    ID         int64  `json:"id"`
    ShareID    int64  `json:"share_id"`
    Enabled    bool   `json:"enabled"`
    ShareName  string `json:"share_name"`
    Comment    string `json:"comment"`
    Browseable bool   `json:"browseable"`
    ReadOnly   bool   `json:"read_only"`
    GuestOK    bool   `json:"guest_ok"`
    ValidUsers string `json:"valid_users"`
}

// Init opens a database connection to the provided sqlite file path.
func Init(path string) error {
    var err error
    Conn, err = sql.Open("sqlite3", path)
    if err != nil {
        return fmt.Errorf("open db: %w", err)
    }
    // Simple ping to verify
    if err := Conn.Ping(); err != nil {
        return fmt.Errorf("ping db: %w", err)
    }
    return nil
}

func Close() error {
    if Conn == nil {
        return nil
    }
    return Conn.Close()
}

func ListGroups() ([]Group, error) {
    rows, err := Conn.Query("SELECT id, name, description FROM groups ORDER BY name")
    if err != nil {
        return nil, err
    }
    defer rows.Close()
    var out []Group
    for rows.Next() {
        var g Group
        if err := rows.Scan(&g.ID, &g.Name, &g.Description); err != nil {
            return nil, err
        }
        out = append(out, g)
    }
    return out, nil
}

func CreateGroup(name, description string) (int64, error) {
    res, err := Conn.Exec("INSERT INTO groups(name, description) VALUES(?, ?)", name, description)
    if err != nil {
        return 0, err
    }
    return res.LastInsertId()
}

func ListGroupMembers(groupID int64) ([]User, error) {
    rows, err := Conn.Query(`SELECT u.id, u.username FROM users u JOIN group_members gm ON gm.user_id = u.id WHERE gm.group_id = ? ORDER BY u.username`, groupID)
    if err != nil {
        return nil, err
    }
    defer rows.Close()
    var out []User
    for rows.Next() {
        var u User
        if err := rows.Scan(&u.ID, &u.Username); err != nil {
            return nil, err
        }
        out = append(out, u)
    }
    return out, nil
}

func AddGroupMember(groupID, userID int64) error {
    _, err := Conn.Exec("INSERT OR IGNORE INTO group_members(group_id, user_id) VALUES(?, ?)", groupID, userID)
    return err
}

func RemoveGroupMember(groupID, userID int64) error {
    _, err := Conn.Exec("DELETE FROM group_members WHERE group_id = ? AND user_id = ?", groupID, userID)
    return err
}

// --- NFS Share Management ---

func ListNFSShares() ([]NFSShare, error) {
    rows, err := Conn.Query("SELECT id, share_id, enabled, client_spec, options FROM nfs_shares ORDER BY id")
    if err != nil {
        return nil, err
    }
    defer rows.Close()
    var out []NFSShare
    for rows.Next() {
        var n NFSShare
        var enabled int
        if err := rows.Scan(&n.ID, &n.ShareID, &enabled, &n.ClientSpec, &n.Options); err != nil {
            return nil, err
        }
        n.Enabled = enabled != 0
        out = append(out, n)
    }
    return out, nil
}

func CreateNFSShare(shareID int64, clientSpec, options string) (int64, error) {
    res, err := Conn.Exec("INSERT INTO nfs_shares(share_id, client_spec, options) VALUES(?, ?, ?)", shareID, clientSpec, options)
    if err != nil {
        return 0, err
    }
    return res.LastInsertId()
}

func UpdateNFSShare(id int64, enabled bool, clientSpec, options string) error {
    en := 0
    if enabled {
        en = 1
    }
    _, err := Conn.Exec("UPDATE nfs_shares SET enabled = ?, client_spec = ?, options = ? WHERE id = ?", en, clientSpec, options, id)
    return err
}

func DeleteNFSShare(id int64) error {
    _, err := Conn.Exec("DELETE FROM nfs_shares WHERE id = ?", id)
    return err
}

// --- SMB Share Management ---

func ListSMBShares() ([]SMBShare, error) {
    rows, err := Conn.Query("SELECT id, share_id, enabled, share_name, comment, browseable, read_only, guest_ok, valid_users FROM smb_shares ORDER BY share_name")
    if err != nil {
        return nil, err
    }
    defer rows.Close()
    var out []SMBShare
    for rows.Next() {
        var s SMBShare
        var enabled, browseable, readOnly, guestOK int
        if err := rows.Scan(&s.ID, &s.ShareID, &enabled, &s.ShareName, &s.Comment, &browseable, &readOnly, &guestOK, &s.ValidUsers); err != nil {
            return nil, err
        }
        s.Enabled = enabled != 0
        s.Browseable = browseable != 0
        s.ReadOnly = readOnly != 0
        s.GuestOK = guestOK != 0
        out = append(out, s)
    }
    return out, nil
}

func CreateSMBShare(shareID int64, shareName, comment, validUsers string, browseable, readOnly, guestOK bool) (int64, error) {
    br := 0
    if browseable {
        br = 1
    }
    ro := 0
    if readOnly {
        ro = 1
    }
    gok := 0
    if guestOK {
        gok = 1
    }
    res, err := Conn.Exec("INSERT INTO smb_shares(share_id, share_name, comment, browseable, read_only, guest_ok, valid_users) VALUES(?, ?, ?, ?, ?, ?, ?)",
        shareID, shareName, comment, br, ro, gok, validUsers)
    if err != nil {
        return 0, err
    }
    return res.LastInsertId()
}

func UpdateSMBShare(id int64, enabled bool, comment, validUsers string, browseable, readOnly, guestOK bool) error {
    en := 0
    if enabled {
        en = 1
    }
    br := 0
    if browseable {
        br = 1
    }
    ro := 0
    if readOnly {
        ro = 1
    }
    gok := 0
    if guestOK {
        gok = 1
    }
    _, err := Conn.Exec("UPDATE smb_shares SET enabled = ?, comment = ?, browseable = ?, read_only = ?, guest_ok = ?, valid_users = ? WHERE id = ?",
        en, comment, br, ro, gok, validUsers, id)
    return err
}

func DeleteSMBShare(id int64) error {
    _, err := Conn.Exec("DELETE FROM smb_shares WHERE id = ?", id)
    return err
}

// --- Shared Folder helpers (for exports) ---

func GetSharedFolder(id int64) (*SharedFolder, error) {
    var sf SharedFolder
    err := Conn.QueryRow("SELECT id, pool_id, name, relative_path FROM shared_folders WHERE id = ?", id).Scan(&sf.ID, &sf.PoolID, &sf.Name, &sf.RelativePath)
    if err != nil {
        return nil, err
    }
    return &sf, nil
}

func GetStoragePoolPath(poolID int64) (string, error) {
    var path string
    err := Conn.QueryRow("SELECT path_on_disk FROM storage_pools WHERE id = ?", poolID).Scan(&path)
    return path, err
}

// --- User Management ---

func ListUsers() ([]User, error) {
    rows, err := Conn.Query("SELECT id, username, is_admin FROM users ORDER BY username")
    if err != nil {
        return nil, err
    }
    defer rows.Close()
    var out []User
    for rows.Next() {
        var u User
        var isAdmin int
        if err := rows.Scan(&u.ID, &u.Username, &isAdmin); err != nil {
            return nil, err
        }
        u.IsAdmin = isAdmin != 0
        out = append(out, u)
    }
    return out, nil
}

func CreateUser(username, password string, isAdmin bool) (int64, error) {
    hashedPassword, err := bcrypt.GenerateFromPassword([]byte(password), bcrypt.DefaultCost)
    if err != nil {
        return 0, err
    }
    adminVal := 0
    if isAdmin {
        adminVal = 1
    }
    res, err := Conn.Exec("INSERT INTO users(username, password_hash, is_admin) VALUES(?, ?, ?)", 
        username, string(hashedPassword), adminVal)
    if err != nil {
        return 0, err
    }
    return res.LastInsertId()
}

func GetUserByUsername(username string) (*User, error) {
    var u User
    var isAdmin int
    err := Conn.QueryRow("SELECT id, username, password_hash, is_admin FROM users WHERE username = ?", 
        username).Scan(&u.ID, &u.Username, &u.PasswordHash, &isAdmin)
    if err != nil {
        return nil, err
    }
    u.IsAdmin = isAdmin != 0
    return &u, nil
}

func GetUserByID(id int64) (*User, error) {
    var u User
    var isAdmin int
    err := Conn.QueryRow("SELECT id, username, password_hash, is_admin FROM users WHERE id = ?", 
        id).Scan(&u.ID, &u.Username, &u.PasswordHash, &isAdmin)
    if err != nil {
        return nil, err
    }
    u.IsAdmin = isAdmin != 0
    return &u, nil
}

func UpdateUserPassword(userID int64, newPassword string) error {
    hashedPassword, err := bcrypt.GenerateFromPassword([]byte(newPassword), bcrypt.DefaultCost)
    if err != nil {
        return err
    }
    _, err = Conn.Exec("UPDATE users SET password_hash = ? WHERE id = ?", string(hashedPassword), userID)
    return err
}

func DeleteUser(userID int64) error {
    _, err := Conn.Exec("DELETE FROM users WHERE id = ?", userID)
    return err
}

func ValidatePassword(hashedPassword, password string) bool {
    err := bcrypt.CompareHashAndPassword([]byte(hashedPassword), []byte(password))
    return err == nil
}

// --- Storage Pool Management ---

func ListStoragePools() ([]StoragePool, error) {
    rows, err := Conn.Query("SELECT id, name, path_on_disk, COALESCE(created_at, '') FROM storage_pools ORDER BY name")
    if err != nil {
        return nil, err
    }
    defer rows.Close()
    var out []StoragePool
    for rows.Next() {
        var sp StoragePool
        if err := rows.Scan(&sp.ID, &sp.Name, &sp.PathOnDisk, &sp.CreatedAt); err != nil {
            return nil, err
        }
        out = append(out, sp)
    }
    return out, nil
}

func CreateStoragePool(name, pathOnDisk string) (int64, error) {
    res, err := Conn.Exec("INSERT INTO storage_pools(name, path_on_disk) VALUES(?, ?)", name, pathOnDisk)
    if err != nil {
        return 0, err
    }
    return res.LastInsertId()
}

func DeleteStoragePool(id int64) error {
    _, err := Conn.Exec("DELETE FROM storage_pools WHERE id = ?", id)
    return err
}

// --- Shared Folder Management ---

func ListSharedFolders() ([]SharedFolder, error) {
    rows, err := Conn.Query("SELECT id, pool_id, name, relative_path, COALESCE(created_at, '') FROM shared_folders ORDER BY name")
    if err != nil {
        return nil, err
    }
    defer rows.Close()
    var out []SharedFolder
    for rows.Next() {
        var sf SharedFolder
        if err := rows.Scan(&sf.ID, &sf.PoolID, &sf.Name, &sf.RelativePath, &sf.CreatedAt); err != nil {
            return nil, err
        }
        out = append(out, sf)
    }
    return out, nil
}

func CreateSharedFolder(poolID int64, name, relativePath string) (int64, error) {
    res, err := Conn.Exec("INSERT INTO shared_folders(pool_id, name, relative_path) VALUES(?, ?, ?)", 
        poolID, name, relativePath)
    if err != nil {
        return 0, err
    }
    return res.LastInsertId()
}

func DeleteSharedFolder(id int64) error {
    _, err := Conn.Exec("DELETE FROM shared_folders WHERE id = ?", id)
    return err
}

func UpdateSharedFolder(id int64, name, relativePath string) error {
    _, err := Conn.Exec("UPDATE shared_folders SET name = ?, relative_path = ? WHERE id = ?", 
        name, relativePath, id)
    return err
}

func UpdateStoragePool(id int64, name, pathOnDisk string) error {
    _, err := Conn.Exec("UPDATE storage_pools SET name = ?, path_on_disk = ? WHERE id = ?", 
        name, pathOnDisk, id)
    return err
}

// --- Permission Management ---

func ListUserPermissions(userID int64) ([]Permission, error) {
    rows, err := Conn.Query("SELECT user_id, share_id, permission_level FROM permissions WHERE user_id = ?", userID)
    if err != nil {
        return nil, err
    }
    defer rows.Close()
    var out []Permission
    for rows.Next() {
        var p Permission
        if err := rows.Scan(&p.UserID, &p.ShareID, &p.PermissionLevel); err != nil {
            return nil, err
        }
        out = append(out, p)
    }
    return out, nil
}

func ListSharePermissions(shareID int64) ([]Permission, error) {
    rows, err := Conn.Query("SELECT user_id, share_id, permission_level FROM permissions WHERE share_id = ?", shareID)
    if err != nil {
        return nil, err
    }
    defer rows.Close()
    var out []Permission
    for rows.Next() {
        var p Permission
        if err := rows.Scan(&p.UserID, &p.ShareID, &p.PermissionLevel); err != nil {
            return nil, err
        }
        out = append(out, p)
    }
    return out, nil
}

func GrantUserPermission(userID, shareID int64, permissionLevel string) error {
    _, err := Conn.Exec("INSERT OR REPLACE INTO permissions(user_id, share_id, permission_level) VALUES(?, ?, ?)", 
        userID, shareID, permissionLevel)
    return err
}

func RevokeUserPermission(userID, shareID int64) error {
    _, err := Conn.Exec("DELETE FROM permissions WHERE user_id = ? AND share_id = ?", userID, shareID)
    return err
}

// --- Group Permission Management ---

func GrantGroupPermission(groupID, shareID int64, permissionLevel string) error {
    _, err := Conn.Exec("INSERT OR REPLACE INTO group_permissions(group_id, share_id, permission_level) VALUES(?, ?, ?)", 
        groupID, shareID, permissionLevel)
    return err
}

func RevokeGroupPermission(groupID, shareID int64) error {
    _, err := Conn.Exec("DELETE FROM group_permissions WHERE group_id = ? AND share_id = ?", groupID, shareID) 
    return err
}

// --- Session Management ---

func CreateSession(userID int64, sessionID string, duration time.Duration) error {
    expiresAt := time.Now().Add(duration)
    _, err := Conn.Exec("INSERT INTO sessions(id, user_id, created_at, expires_at) VALUES(?, ?, ?, ?)", 
        sessionID, userID, time.Now(), expiresAt)
    return err
}

func GetSession(sessionID string) (*Session, error) {
    var s Session
    err := Conn.QueryRow("SELECT id, user_id, created_at, expires_at FROM sessions WHERE id = ? AND expires_at > ?", 
        sessionID, time.Now()).Scan(&s.ID, &s.UserID, &s.CreatedAt, &s.ExpiresAt)
    if err != nil {
        return nil, err
    }
    return &s, nil
}

func DeleteSession(sessionID string) error {
    _, err := Conn.Exec("DELETE FROM sessions WHERE id = ?", sessionID)
    return err
}

func CleanupExpiredSessions() error {
    _, err := Conn.Exec("DELETE FROM sessions WHERE expires_at <= ?", time.Now())
    return err
}
