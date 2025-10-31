package main

import (
    "crypto/rand"
    "encoding/hex"
    "encoding/json"
    "net/http"
    "strconv"
    "time"

    "gonas/internal/db"
)

// --- Authentication Handlers ---

func handleLogin(w http.ResponseWriter, r *http.Request) {
    if r.Method != http.MethodPost {
        http.Error(w, "method not allowed", http.StatusMethodNotAllowed)
        return
    }

    var payload struct {
        Username string `json:"username"`
        Password string `json:"password"`
    }

    if err := json.NewDecoder(r.Body).Decode(&payload); err != nil {
        http.Error(w, "invalid json", http.StatusBadRequest)
        return
    }

    user, err := db.GetUserByUsername(payload.Username)
    if err != nil {
        http.Error(w, "invalid credentials", http.StatusUnauthorized)
        return
    }

    if !db.ValidatePassword(user.PasswordHash, payload.Password) {
        http.Error(w, "invalid credentials", http.StatusUnauthorized)
        return
    }

    // Create session
    sessionID, err := generateSessionID()
    if err != nil {
        http.Error(w, "internal error", http.StatusInternalServerError)
        return
    }

    if err := db.CreateSession(user.ID, sessionID, 24*time.Hour); err != nil {
        http.Error(w, "internal error", http.StatusInternalServerError)
        return
    }

    // Set cookie
    http.SetCookie(w, &http.Cookie{
        Name:     "gonas_session",
        Value:    sessionID,
        HttpOnly: true,
        Secure:   false, // Set to true in production with HTTPS
        Path:     "/",
        MaxAge:   24 * 60 * 60, // 24 hours
    })

    writeJSON(w, map[string]interface{}{
        "status": "ok",
        "user":   user,
    })
}

func handleLogout(w http.ResponseWriter, r *http.Request) {
    if r.Method != http.MethodPost {
        http.Error(w, "method not allowed", http.StatusMethodNotAllowed)
        return
    }

    sessionCookie, err := r.Cookie("gonas_session")
    if err == nil {
        db.DeleteSession(sessionCookie.Value)
    }

    // Clear cookie
    http.SetCookie(w, &http.Cookie{
        Name:     "gonas_session",
        Value:    "",
        HttpOnly: true,
        Path:     "/",
        MaxAge:   -1,
    })

    writeJSON(w, map[string]string{"status": "ok"})
}

func handleMe(w http.ResponseWriter, r *http.Request) {
    user := getCurrentUser(r)
    if user == nil {
        http.Error(w, "unauthorized", http.StatusUnauthorized)
        return
    }
    writeJSON(w, user)
}

// --- User Management Handlers ---

func handleUsers(w http.ResponseWriter, r *http.Request) {
    // Check admin permission
    user := getCurrentUser(r)
    if user == nil || !user.IsAdmin {
        http.Error(w, "forbidden", http.StatusForbidden)
        return
    }

    switch r.Method {
    case http.MethodGet:
        users, err := db.ListUsers()
        if err != nil {
            http.Error(w, err.Error(), http.StatusInternalServerError)
            return
        }
        writeJSON(w, users)
    case http.MethodPost:
        var payload struct {
            Username string `json:"username"`
            Password string `json:"password"`
            IsAdmin  bool   `json:"is_admin"`
        }
        if err := json.NewDecoder(r.Body).Decode(&payload); err != nil {
            http.Error(w, "invalid json", http.StatusBadRequest)
            return
        }
        id, err := db.CreateUser(payload.Username, payload.Password, payload.IsAdmin)
        if err != nil {
            http.Error(w, err.Error(), http.StatusInternalServerError)
            return
        }
        writeJSON(w, map[string]interface{}{"id": id})
    default:
        http.Error(w, "method not allowed", http.StatusMethodNotAllowed)
    }
}

func handleUserByID(w http.ResponseWriter, r *http.Request) {
    // Check admin permission
    user := getCurrentUser(r)
    if user == nil || !user.IsAdmin {
        http.Error(w, "forbidden", http.StatusForbidden)
        return
    }

    idStr := r.URL.Path[len("/api/v1/users/"):]
    id, err := strconv.ParseInt(idStr, 10, 64)
    if err != nil {
        http.Error(w, "invalid id", http.StatusBadRequest)
        return
    }

    switch r.Method {
    case http.MethodPut:
        var payload struct {
            Password string `json:"password"`
        }
        if err := json.NewDecoder(r.Body).Decode(&payload); err != nil {
            http.Error(w, "invalid json", http.StatusBadRequest)
            return
        }
        if err := db.UpdateUserPassword(id, payload.Password); err != nil {
            http.Error(w, err.Error(), http.StatusInternalServerError)
            return
        }
        writeJSON(w, map[string]string{"status": "ok"})
    case http.MethodDelete:
        if err := db.DeleteUser(id); err != nil {
            http.Error(w, err.Error(), http.StatusInternalServerError)
            return
        }
        writeJSON(w, map[string]string{"status": "ok"})
    default:
        http.Error(w, "method not allowed", http.StatusMethodNotAllowed)
    }
}

// --- Storage Pool Handlers ---

func handleStoragePools(w http.ResponseWriter, r *http.Request) {
    // Check admin permission
    user := getCurrentUser(r)
    if user == nil || !user.IsAdmin {
        http.Error(w, "forbidden", http.StatusForbidden)
        return
    }

    switch r.Method {
    case http.MethodGet:
        pools, err := db.ListStoragePools()
        if err != nil {
            http.Error(w, err.Error(), http.StatusInternalServerError)
            return
        }
        writeJSON(w, pools)
    case http.MethodPost:
        var payload struct {
            Name       string `json:"name"`
            PathOnDisk string `json:"path_on_disk"`
        }
        if err := json.NewDecoder(r.Body).Decode(&payload); err != nil {
            http.Error(w, "invalid json", http.StatusBadRequest)
            return
        }
        id, err := db.CreateStoragePool(payload.Name, payload.PathOnDisk)
        if err != nil {
            http.Error(w, err.Error(), http.StatusInternalServerError)
            return
        }
        writeJSON(w, map[string]interface{}{"id": id})
    default:
        http.Error(w, "method not allowed", http.StatusMethodNotAllowed)
    }
}

func handleStoragePoolByID(w http.ResponseWriter, r *http.Request) {
    // Check admin permission
    user := getCurrentUser(r)
    if user == nil || !user.IsAdmin {
        http.Error(w, "forbidden", http.StatusForbidden)
        return
    }

    idStr := r.URL.Path[len("/api/v1/storage-pools/"):]
    id, err := strconv.ParseInt(idStr, 10, 64)
    if err != nil {
        http.Error(w, "invalid id", http.StatusBadRequest)
        return
    }

    switch r.Method {
    case http.MethodPut:
        var payload struct {
            Name       string `json:"name"`
            PathOnDisk string `json:"path_on_disk"`
        }
        if err := json.NewDecoder(r.Body).Decode(&payload); err != nil {
            http.Error(w, "invalid json", http.StatusBadRequest)
            return
        }
        if err := db.UpdateStoragePool(id, payload.Name, payload.PathOnDisk); err != nil {
            http.Error(w, err.Error(), http.StatusInternalServerError)
            return
        }
        writeJSON(w, map[string]string{"status": "ok"})
    case http.MethodDelete:
        if err := db.DeleteStoragePool(id); err != nil {
            http.Error(w, err.Error(), http.StatusInternalServerError)
            return
        }
        writeJSON(w, map[string]string{"status": "ok"})
    default:
        http.Error(w, "method not allowed", http.StatusMethodNotAllowed)
    }
}

// --- Shared Folder Handlers ---

func handleSharedFolders(w http.ResponseWriter, r *http.Request) {
    user := getCurrentUser(r)
    if user == nil {
        http.Error(w, "unauthorized", http.StatusUnauthorized)
        return
    }

    switch r.Method {
    case http.MethodGet:
        folders, err := db.ListSharedFolders()
        if err != nil {
            http.Error(w, err.Error(), http.StatusInternalServerError)
            return
        }
        writeJSON(w, folders)
    case http.MethodPost:
        if !user.IsAdmin {
            http.Error(w, "forbidden", http.StatusForbidden)
            return
        }
        var payload struct {
            PoolID       int64  `json:"pool_id"`
            Name         string `json:"name"`
            RelativePath string `json:"relative_path"`
        }
        if err := json.NewDecoder(r.Body).Decode(&payload); err != nil {
            http.Error(w, "invalid json", http.StatusBadRequest)
            return
        }
        id, err := db.CreateSharedFolder(payload.PoolID, payload.Name, payload.RelativePath)
        if err != nil {
            http.Error(w, err.Error(), http.StatusInternalServerError)
            return
        }
        writeJSON(w, map[string]interface{}{"id": id})
    default:
        http.Error(w, "method not allowed", http.StatusMethodNotAllowed)
    }
}

func handleSharedFolderByID(w http.ResponseWriter, r *http.Request) {
    user := getCurrentUser(r)
    if user == nil || !user.IsAdmin {
        http.Error(w, "forbidden", http.StatusForbidden)
        return
    }

    idStr := r.URL.Path[len("/api/v1/shared-folders/"):]
    id, err := strconv.ParseInt(idStr, 10, 64)
    if err != nil {
        http.Error(w, "invalid id", http.StatusBadRequest)
        return
    }

    switch r.Method {
    case http.MethodPut:
        var payload struct {
            Name         string `json:"name"`
            RelativePath string `json:"relative_path"`
        }
        if err := json.NewDecoder(r.Body).Decode(&payload); err != nil {
            http.Error(w, "invalid json", http.StatusBadRequest)
            return
        }
        if err := db.UpdateSharedFolder(id, payload.Name, payload.RelativePath); err != nil {
            http.Error(w, err.Error(), http.StatusInternalServerError)
            return
        }
        writeJSON(w, map[string]string{"status": "ok"})
    case http.MethodDelete:
        if err := db.DeleteSharedFolder(id); err != nil {
            http.Error(w, err.Error(), http.StatusInternalServerError)
            return
        }
        writeJSON(w, map[string]string{"status": "ok"})
    default:
        http.Error(w, "method not allowed", http.StatusMethodNotAllowed)
    }
}

// --- Permission Handlers ---

func handlePermissions(w http.ResponseWriter, r *http.Request) {
    user := getCurrentUser(r)
    if user == nil || !user.IsAdmin {
        http.Error(w, "forbidden", http.StatusForbidden)
        return
    }

    switch r.Method {
    case http.MethodGet:
        // Get all permissions (simplified - in real app you'd paginate)
        rows, err := db.Conn.Query(`
            SELECT p.user_id, p.share_id, p.permission_level, u.username, s.name as share_name
            FROM permissions p 
            JOIN users u ON p.user_id = u.id 
            JOIN shared_folders s ON p.share_id = s.id
        `)
        if err != nil {
            http.Error(w, err.Error(), http.StatusInternalServerError)
            return
        }
        defer rows.Close()
        
        var permissions []map[string]interface{}
        for rows.Next() {
            var userID, shareID int64
            var permLevel, username, shareName string
            if err := rows.Scan(&userID, &shareID, &permLevel, &username, &shareName); err != nil {
                http.Error(w, err.Error(), http.StatusInternalServerError)
                return
            }
            permissions = append(permissions, map[string]interface{}{
                "user_id": userID,
                "share_id": shareID,
                "permission_level": permLevel,
                "username": username,
                "share_name": shareName,
            })
        }
        writeJSON(w, permissions)
    case http.MethodPost:
        var payload struct {
            UserID          *int64 `json:"user_id,omitempty"`
            GroupID         *int64 `json:"group_id,omitempty"`
            ShareID         int64  `json:"share_id"`
            PermissionLevel string `json:"permission_level"`
        }
        if err := json.NewDecoder(r.Body).Decode(&payload); err != nil {
            http.Error(w, "invalid json", http.StatusBadRequest)
            return
        }
        
        if payload.UserID != nil {
            if err := db.GrantUserPermission(*payload.UserID, payload.ShareID, payload.PermissionLevel); err != nil {
                http.Error(w, err.Error(), http.StatusInternalServerError)
                return
            }
        } else if payload.GroupID != nil {
            if err := db.GrantGroupPermission(*payload.GroupID, payload.ShareID, payload.PermissionLevel); err != nil {
                http.Error(w, err.Error(), http.StatusInternalServerError)
                return
            }
        } else {
            http.Error(w, "must specify either user_id or group_id", http.StatusBadRequest)
            return
        }
        writeJSON(w, map[string]string{"status": "ok"})
    case http.MethodPut:
        // Update existing permission
        var payload struct {
            UserID          *int64 `json:"user_id,omitempty"`
            GroupID         *int64 `json:"group_id,omitempty"`
            ShareID         int64  `json:"share_id"`
            PermissionLevel string `json:"permission_level"`
        }
        if err := json.NewDecoder(r.Body).Decode(&payload); err != nil {
            http.Error(w, "invalid json", http.StatusBadRequest)
            return
        }
        
        if payload.UserID != nil {
            if err := db.GrantUserPermission(*payload.UserID, payload.ShareID, payload.PermissionLevel); err != nil {
                http.Error(w, err.Error(), http.StatusInternalServerError)
                return
            }
        } else if payload.GroupID != nil {
            if err := db.GrantGroupPermission(*payload.GroupID, payload.ShareID, payload.PermissionLevel); err != nil {
                http.Error(w, err.Error(), http.StatusInternalServerError)
                return
            }
        } else {
            http.Error(w, "must specify either user_id or group_id", http.StatusBadRequest)
            return
        }
        writeJSON(w, map[string]string{"status": "ok"})
    case http.MethodDelete:
        var payload struct {
            UserID  int64 `json:"user_id"`
            ShareID int64 `json:"share_id"`
        }
        if err := json.NewDecoder(r.Body).Decode(&payload); err != nil {
            http.Error(w, "invalid json", http.StatusBadRequest)
            return
        }
        if err := db.RevokeUserPermission(payload.UserID, payload.ShareID); err != nil {
            http.Error(w, err.Error(), http.StatusInternalServerError)
            return
        }
        writeJSON(w, map[string]string{"status": "ok"})
    default:
        http.Error(w, "method not allowed", http.StatusMethodNotAllowed)
    }
}

// --- Helper Functions ---

func generateSessionID() (string, error) {
    bytes := make([]byte, 32)
    if _, err := rand.Read(bytes); err != nil {
        return "", err
    }
    return hex.EncodeToString(bytes), nil
}

func getCurrentUser(r *http.Request) *db.User {
    sessionCookie, err := r.Cookie("gonas_session")
    if err != nil {
        return nil
    }

    session, err := db.GetSession(sessionCookie.Value)
    if err != nil {
        return nil
    }

    user, err := db.GetUserByID(session.UserID)
    if err != nil {
        return nil
    }

    return user
}