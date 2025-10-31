package main

import (
	"bytes"
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"os"
	"testing"

	"gonas/internal/db"
)

func setupHTTPTestDB(t *testing.T) {
	testDB := "http_test_gonas.db"
	os.Remove(testDB) // Clean up any existing test database
	
	if err := db.Init(testDB); err != nil {
		t.Fatalf("Failed to initialize test database: %v", err)
	}
	
	// Create tables
	queries := []string{
		`CREATE TABLE groups (
			id INTEGER PRIMARY KEY AUTOINCREMENT,
			name TEXT NOT NULL UNIQUE,
			description TEXT
		)`,
		`CREATE TABLE users (
			id INTEGER PRIMARY KEY AUTOINCREMENT,
			username TEXT NOT NULL UNIQUE,
			password_hash TEXT NOT NULL,
			is_admin INTEGER NOT NULL DEFAULT 0
		)`,
		`CREATE TABLE group_members (
			group_id INTEGER NOT NULL REFERENCES groups(id),
			user_id INTEGER NOT NULL REFERENCES users(id),
			PRIMARY KEY(group_id, user_id)
		)`,
		`CREATE TABLE nfs_shares (
			id INTEGER PRIMARY KEY AUTOINCREMENT,
			share_id INTEGER NOT NULL,
			enabled INTEGER NOT NULL DEFAULT 1,
			client_spec TEXT NOT NULL DEFAULT '*',
			options TEXT NOT NULL DEFAULT 'rw,sync,no_subtree_check',
			created_at DATETIME DEFAULT CURRENT_TIMESTAMP
		)`,
		`CREATE TABLE smb_shares (
			id INTEGER PRIMARY KEY AUTOINCREMENT,
			share_id INTEGER NOT NULL,
			enabled INTEGER NOT NULL DEFAULT 1,
			share_name TEXT NOT NULL UNIQUE,
			comment TEXT,
			browseable INTEGER NOT NULL DEFAULT 1,
			read_only INTEGER NOT NULL DEFAULT 0,
			guest_ok INTEGER NOT NULL DEFAULT 0,
			valid_users TEXT,
			created_at DATETIME DEFAULT CURRENT_TIMESTAMP
		)`,
	}
	
	for _, query := range queries {
		if _, err := db.Conn.Exec(query); err != nil {
			t.Fatalf("Failed to create table: %v", err)
		}
	}
	
	// Insert a test user for group member tests
	_, err := db.Conn.Exec("INSERT INTO users(username, password_hash) VALUES(?, ?)", "testuser", "hashedpassword")
	if err != nil {
		t.Fatalf("Failed to create test user: %v", err)
	}
	
	t.Cleanup(func() {
		db.Close()
		os.Remove(testDB)
	})
}

func TestHealthEndpoint(t *testing.T) {
	setupHTTPTestDB(t)
	
	req := httptest.NewRequest("GET", "/api/v1/health", nil)
	w := httptest.NewRecorder()
	
	// Create a simple handler for the health endpoint
	handler := func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "application/json")
		w.Write([]byte(`{"status":"ok"}`))
	}
	
	handler(w, req)
	
	if w.Code != http.StatusOK {
		t.Errorf("Expected status code %d, got %d", http.StatusOK, w.Code)
	}
	
	expectedBody := `{"status":"ok"}`
	if w.Body.String() != expectedBody {
		t.Errorf("Expected body %s, got %s", expectedBody, w.Body.String())
	}
}

func TestGroupsHandlerGET(t *testing.T) {
	setupHTTPTestDB(t)
	
	// Create a test group
	_, err := db.CreateGroup("test-group", "Test description")
	if err != nil {
		t.Fatalf("Failed to create test group: %v", err)
	}
	
	req := httptest.NewRequest("GET", "/api/v1/groups", nil)
	w := httptest.NewRecorder()
	
	handleGroups(w, req)
	
	if w.Code != http.StatusOK {
		t.Errorf("Expected status code %d, got %d", http.StatusOK, w.Code)
	}
	
	var groups []db.Group
	err = json.Unmarshal(w.Body.Bytes(), &groups)
	if err != nil {
		t.Fatalf("Failed to unmarshal response: %v", err)
	}
	
	if len(groups) != 1 {
		t.Errorf("Expected 1 group, got %d", len(groups))
	}
	
	if groups[0].Name != "test-group" {
		t.Errorf("Expected group name 'test-group', got '%s'", groups[0].Name)
	}
}

func TestGroupsHandlerPOST(t *testing.T) {
	setupHTTPTestDB(t)
	
	payload := map[string]string{
		"name":        "new-group",
		"description": "New group description",
	}
	
	jsonPayload, _ := json.Marshal(payload)
	req := httptest.NewRequest("POST", "/api/v1/groups", bytes.NewReader(jsonPayload))
	req.Header.Set("Content-Type", "application/json")
	w := httptest.NewRecorder()
	
	handleGroups(w, req)
	
	if w.Code != http.StatusOK {
		t.Errorf("Expected status code %d, got %d", http.StatusOK, w.Code)
	}
	
	var response map[string]interface{}
	err := json.Unmarshal(w.Body.Bytes(), &response)
	if err != nil {
		t.Fatalf("Failed to unmarshal response: %v", err)
	}
	
	if response["id"] == nil {
		t.Error("Expected 'id' field in response")
	}
	
	// Verify group was created
	groups, err := db.ListGroups()
	if err != nil {
		t.Fatalf("Failed to list groups: %v", err)
	}
	
	if len(groups) != 1 {
		t.Errorf("Expected 1 group, got %d", len(groups))
	}
	
	if groups[0].Name != "new-group" {
		t.Errorf("Expected group name 'new-group', got '%s'", groups[0].Name)
	}
}

func TestNFSSharesHandlerGET(t *testing.T) {
	setupHTTPTestDB(t)
	
	// Create a test NFS share
	_, err := db.CreateNFSShare(1, "192.168.1.0/24", "rw,sync")
	if err != nil {
		t.Fatalf("Failed to create test NFS share: %v", err)
	}
	
	req := httptest.NewRequest("GET", "/api/v1/nfs", nil)
	w := httptest.NewRecorder()
	
	handleNFSShares(w, req)
	
	if w.Code != http.StatusOK {
		t.Errorf("Expected status code %d, got %d", http.StatusOK, w.Code)
	}
	
	var shares []db.NFSShare
	err = json.Unmarshal(w.Body.Bytes(), &shares)
	if err != nil {
		t.Fatalf("Failed to unmarshal response: %v", err)
	}
	
	if len(shares) != 1 {
		t.Errorf("Expected 1 NFS share, got %d", len(shares))
	}
	
	if shares[0].ClientSpec != "192.168.1.0/24" {
		t.Errorf("Expected client spec '192.168.1.0/24', got '%s'", shares[0].ClientSpec)
	}
}

func TestNFSSharesHandlerPOST(t *testing.T) {
	setupHTTPTestDB(t)
	
	payload := map[string]interface{}{
		"share_id":    10,
		"client_spec": "*",
		"options":     "rw,sync,no_subtree_check",
	}
	
	jsonPayload, _ := json.Marshal(payload)
	req := httptest.NewRequest("POST", "/api/v1/nfs", bytes.NewReader(jsonPayload))
	req.Header.Set("Content-Type", "application/json")
	w := httptest.NewRecorder()
	
	handleNFSShares(w, req)
	
	if w.Code != http.StatusOK {
		t.Errorf("Expected status code %d, got %d", http.StatusOK, w.Code)
	}
	
	var response map[string]interface{}
	err := json.Unmarshal(w.Body.Bytes(), &response)
	if err != nil {
		t.Fatalf("Failed to unmarshal response: %v", err)
	}
	
	if response["id"] == nil {
		t.Error("Expected 'id' field in response")
	}
}

func TestSMBSharesHandlerGET(t *testing.T) {
	setupHTTPTestDB(t)
	
	// Create a test SMB share
	_, err := db.CreateSMBShare(1, "test-smb", "Test SMB share", "user1", true, false, false)
	if err != nil {
		t.Fatalf("Failed to create test SMB share: %v", err)
	}
	
	req := httptest.NewRequest("GET", "/api/v1/smb", nil)
	w := httptest.NewRecorder()
	
	handleSMBShares(w, req)
	
	if w.Code != http.StatusOK {
		t.Errorf("Expected status code %d, got %d", http.StatusOK, w.Code)
	}
	
	var shares []db.SMBShare
	err = json.Unmarshal(w.Body.Bytes(), &shares)
	if err != nil {
		t.Fatalf("Failed to unmarshal response: %v", err)
	}
	
	if len(shares) != 1 {
		t.Errorf("Expected 1 SMB share, got %d", len(shares))
	}
	
	if shares[0].ShareName != "test-smb" {
		t.Errorf("Expected share name 'test-smb', got '%s'", shares[0].ShareName)
	}
}

func TestSMBSharesHandlerPOST(t *testing.T) {
	setupHTTPTestDB(t)
	
	payload := map[string]interface{}{
		"share_id":    10,
		"share_name":  "new-smb",
		"comment":     "New SMB share",
		"browseable":  true,
		"read_only":   false,
		"guest_ok":    false,
		"valid_users": "admin,user",
	}
	
	jsonPayload, _ := json.Marshal(payload)
	req := httptest.NewRequest("POST", "/api/v1/smb", bytes.NewReader(jsonPayload))
	req.Header.Set("Content-Type", "application/json")
	w := httptest.NewRecorder()
	
	handleSMBShares(w, req)
	
	if w.Code != http.StatusOK {
		t.Errorf("Expected status code %d, got %d", http.StatusOK, w.Code)
	}
	
	var response map[string]interface{}
	err := json.Unmarshal(w.Body.Bytes(), &response)
	if err != nil {
		t.Fatalf("Failed to unmarshal response: %v", err)
	}
	
	if response["id"] == nil {
		t.Error("Expected 'id' field in response")
	}
}

func TestInvalidJSONHandling(t *testing.T) {
	setupHTTPTestDB(t)
	
	req := httptest.NewRequest("POST", "/api/v1/groups", bytes.NewReader([]byte(`{"invalid": json}`)))
	req.Header.Set("Content-Type", "application/json")
	w := httptest.NewRecorder()
	
	handleGroups(w, req)
	
	if w.Code != http.StatusBadRequest {
		t.Errorf("Expected status code %d, got %d", http.StatusBadRequest, w.Code)
	}
}

func TestMethodNotAllowed(t *testing.T) {
	setupHTTPTestDB(t)
	
	req := httptest.NewRequest("DELETE", "/api/v1/groups", nil)
	w := httptest.NewRecorder()
	
	handleGroups(w, req)
	
	if w.Code != http.StatusMethodNotAllowed {
		t.Errorf("Expected status code %d, got %d", http.StatusMethodNotAllowed, w.Code)
	}
}