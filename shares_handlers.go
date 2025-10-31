package main

import (
    "encoding/json"
    "net/http"
    "strconv"

    "gonas/internal/db"
)

// --- NFS Share Handlers ---

func handleNFSShares(w http.ResponseWriter, r *http.Request) {
    switch r.Method {
    case http.MethodGet:
        shares, err := db.ListNFSShares()
        if err != nil {
            http.Error(w, err.Error(), http.StatusInternalServerError)
            return
        }
        writeJSON(w, shares)
    case http.MethodPost:
        var payload struct {
            ShareID    int64  `json:"share_id"`
            ClientSpec string `json:"client_spec"`
            Options    string `json:"options"`
        }
        if err := json.NewDecoder(r.Body).Decode(&payload); err != nil {
            http.Error(w, "invalid json", http.StatusBadRequest)
            return
        }
        id, err := db.CreateNFSShare(payload.ShareID, payload.ClientSpec, payload.Options)
        if err != nil {
            http.Error(w, err.Error(), http.StatusInternalServerError)
            return
        }
        writeJSON(w, map[string]interface{}{"id": id})
    default:
        http.Error(w, "method not allowed", http.StatusMethodNotAllowed)
    }
}

func handleNFSShareByID(w http.ResponseWriter, r *http.Request) {
    // Path: /api/v1/nfs/{id}
    idStr := r.URL.Path[len("/api/v1/nfs/"):]
    id, err := strconv.ParseInt(idStr, 10, 64)
    if err != nil {
        http.Error(w, "invalid id", http.StatusBadRequest)
        return
    }

    switch r.Method {
    case http.MethodPut:
        var payload struct {
            Enabled    bool   `json:"enabled"`
            ClientSpec string `json:"client_spec"`
            Options    string `json:"options"`
        }
        if err := json.NewDecoder(r.Body).Decode(&payload); err != nil {
            http.Error(w, "invalid json", http.StatusBadRequest)
            return
        }
        if err := db.UpdateNFSShare(id, payload.Enabled, payload.ClientSpec, payload.Options); err != nil {
            http.Error(w, err.Error(), http.StatusInternalServerError)
            return
        }
        writeJSON(w, map[string]string{"status": "ok"})
    case http.MethodDelete:
        if err := db.DeleteNFSShare(id); err != nil {
            http.Error(w, err.Error(), http.StatusInternalServerError)
            return
        }
        writeJSON(w, map[string]string{"status": "ok"})
    default:
        http.Error(w, "method not allowed", http.StatusMethodNotAllowed)
    }
}

// --- SMB Share Handlers ---

func handleSMBShares(w http.ResponseWriter, r *http.Request) {
    switch r.Method {
    case http.MethodGet:
        shares, err := db.ListSMBShares()
        if err != nil {
            http.Error(w, err.Error(), http.StatusInternalServerError)
            return
        }
        writeJSON(w, shares)
    case http.MethodPost:
        var payload struct {
            ShareID    int64  `json:"share_id"`
            ShareName  string `json:"share_name"`
            Comment    string `json:"comment"`
            Browseable bool   `json:"browseable"`
            ReadOnly   bool   `json:"read_only"`
            GuestOK    bool   `json:"guest_ok"`
            ValidUsers string `json:"valid_users"`
        }
        if err := json.NewDecoder(r.Body).Decode(&payload); err != nil {
            http.Error(w, "invalid json", http.StatusBadRequest)
            return
        }
        id, err := db.CreateSMBShare(payload.ShareID, payload.ShareName, payload.Comment, payload.ValidUsers, payload.Browseable, payload.ReadOnly, payload.GuestOK)
        if err != nil {
            http.Error(w, err.Error(), http.StatusInternalServerError)
            return
        }
        writeJSON(w, map[string]interface{}{"id": id})
    default:
        http.Error(w, "method not allowed", http.StatusMethodNotAllowed)
    }
}

func handleSMBShareByID(w http.ResponseWriter, r *http.Request) {
    // Path: /api/v1/smb/{id}
    idStr := r.URL.Path[len("/api/v1/smb/"):]
    id, err := strconv.ParseInt(idStr, 10, 64)
    if err != nil {
        http.Error(w, "invalid id", http.StatusBadRequest)
        return
    }

    switch r.Method {
    case http.MethodPut:
        var payload struct {
            Enabled    bool   `json:"enabled"`
            Comment    string `json:"comment"`
            Browseable bool   `json:"browseable"`
            ReadOnly   bool   `json:"read_only"`
            GuestOK    bool   `json:"guest_ok"`
            ValidUsers string `json:"valid_users"`
        }
        if err := json.NewDecoder(r.Body).Decode(&payload); err != nil {
            http.Error(w, "invalid json", http.StatusBadRequest)
            return
        }
        if err := db.UpdateSMBShare(id, payload.Enabled, payload.Comment, payload.ValidUsers, payload.Browseable, payload.ReadOnly, payload.GuestOK); err != nil {
            http.Error(w, err.Error(), http.StatusInternalServerError)
            return
        }
        writeJSON(w, map[string]string{"status": "ok"})
    case http.MethodDelete:
        if err := db.DeleteSMBShare(id); err != nil {
            http.Error(w, err.Error(), http.StatusInternalServerError)
            return
        }
        writeJSON(w, map[string]string{"status": "ok"})
    default:
        http.Error(w, "method not allowed", http.StatusMethodNotAllowed)
    }
}
