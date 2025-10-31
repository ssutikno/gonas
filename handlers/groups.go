package handlers

import (
    "encoding/json"
    "net/http"
    "path"
    "strconv"
    "strings"

    "gonas/internal/db"
)

// handleGroups handles /api/v1/groups for GET (list) and POST (create)
func handleGroups(w http.ResponseWriter, r *http.Request) {
    switch r.Method {
    case http.MethodGet:
        groups, err := db.ListGroups()
        if err != nil {
            http.Error(w, err.Error(), http.StatusInternalServerError)
            return
        }
        writeJSON(w, groups)
    case http.MethodPost:
        var payload struct {
            Name        string `json:"name"`
            Description string `json:"description"`
        }
        if err := json.NewDecoder(r.Body).Decode(&payload); err != nil {
            http.Error(w, "invalid json", http.StatusBadRequest)
            return
        }
        id, err := db.CreateGroup(payload.Name, payload.Description)
        if err != nil {
            http.Error(w, err.Error(), http.StatusInternalServerError)
            return
        }
        writeJSON(w, map[string]interface{}{"id": id})
    default:
        http.Error(w, "method not allowed", http.StatusMethodNotAllowed)
    }
}

// handleGroupSubroutes handles paths under /api/v1/groups/{id}/...
func handleGroupSubroutes(w http.ResponseWriter, r *http.Request) {
    // expected path: /api/v1/groups/{id}/members or /api/v1/groups/{id}/members/{user_id}
    p := r.URL.Path
    // trim prefix
    base := "/api/v1/groups/"
    if len(p) <= len(base) {
        http.NotFound(w, r)
        return
    }
    sub := p[len(base):]
    parts := splitPath(sub)
    if len(parts) < 2 {
        http.NotFound(w, r)
        return
    }
    // parts[0] should be id
    gid, err := strconv.ParseInt(parts[0], 10, 64)
    if err != nil {
        http.Error(w, "invalid group id", http.StatusBadRequest)
        return
    }

    if parts[1] == "members" {
        // members routes
        if len(parts) == 2 {
            switch r.Method {
            case http.MethodGet:
                members, err := db.ListGroupMembers(gid)
                if err != nil {
                    http.Error(w, err.Error(), http.StatusInternalServerError)
                    return
                }
                writeJSON(w, members)
            case http.MethodPost:
                var payload struct{
                    UserID int64 `json:"user_id"`
                }
                if err := json.NewDecoder(r.Body).Decode(&payload); err != nil {
                    http.Error(w, "invalid json", http.StatusBadRequest)
                    return
                }
                if err := db.AddGroupMember(gid, payload.UserID); err != nil {
                    http.Error(w, err.Error(), http.StatusInternalServerError)
                    return
                }
                writeJSON(w, map[string]string{"status":"ok"})
            default:
                http.Error(w, "method not allowed", http.StatusMethodNotAllowed)
            }
            return
        }
        if len(parts) == 3 {
            // delete member: /.../members/{user_id}
            if r.Method == http.MethodDelete {
                uid, err := strconv.ParseInt(parts[2], 10, 64)
                if err != nil {
                    http.Error(w, "invalid user id", http.StatusBadRequest)
                    return
                }
                if err := db.RemoveGroupMember(gid, uid); err != nil {
                    http.Error(w, err.Error(), http.StatusInternalServerError)
                    return
                }
                writeJSON(w, map[string]string{"status":"ok"})
                return
            }
        }
    }
    http.NotFound(w, r)
}

func writeJSON(w http.ResponseWriter, v interface{}) {
    w.Header().Set("Content-Type", "application/json")
    enc := json.NewEncoder(w)
    enc.SetIndent("", "  ")
    _ = enc.Encode(v)
}

// splitPath splits a path and cleans it similar to strings.Split but removes empty parts
func splitPath(p string) []string {
    cleaned := path.Clean("/" + p)
    if cleaned == "/" {
        return nil
    }
    cleaned = strings.TrimPrefix(cleaned, "/")
    parts := strings.Split(cleaned, "/")
    // filter empty
    out := make([]string, 0, len(parts))
    for _, s := range parts {
        if s != "" {
            out = append(out, s)
        }
    }
    return out
}
