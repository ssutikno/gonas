package main

import (
	"os"
	"testing"

	"gonas/internal/db"
)

func TestMain(m *testing.M) {
	// Setup test database
	testDB := "test_gonas.db"
	
	// Clean up any existing test database
	os.Remove(testDB)
	
	// Initialize test database
	if err := db.Init(testDB); err != nil {
		panic("Failed to initialize test database: " + err.Error())
	}
	
	// Create tables
	createTables()
	
	// Run tests
	code := m.Run()
	
	// Cleanup
	db.Close()
	os.Remove(testDB)
	
	os.Exit(code)
}

func createTables() {
	queries := []string{
		`CREATE TABLE IF NOT EXISTS groups (
			id INTEGER PRIMARY KEY AUTOINCREMENT,
			name TEXT NOT NULL UNIQUE,
			description TEXT
		)`,
		`CREATE TABLE IF NOT EXISTS users (
			id INTEGER PRIMARY KEY AUTOINCREMENT,
			username TEXT NOT NULL UNIQUE,
			password_hash TEXT NOT NULL,
			is_admin INTEGER NOT NULL DEFAULT 0
		)`,
		`CREATE TABLE IF NOT EXISTS group_members (
			group_id INTEGER NOT NULL REFERENCES groups(id),
			user_id INTEGER NOT NULL REFERENCES users(id),
			PRIMARY KEY(group_id, user_id)
		)`,
		`CREATE TABLE IF NOT EXISTS shared_folders (
			id INTEGER PRIMARY KEY AUTOINCREMENT,
			pool_id INTEGER NOT NULL,
			name TEXT NOT NULL,
			relative_path TEXT NOT NULL
		)`,
		`CREATE TABLE IF NOT EXISTS nfs_shares (
			id INTEGER PRIMARY KEY AUTOINCREMENT,
			share_id INTEGER NOT NULL REFERENCES shared_folders(id) ON DELETE CASCADE,
			enabled INTEGER NOT NULL DEFAULT 1,
			client_spec TEXT NOT NULL DEFAULT '*',
			options TEXT NOT NULL DEFAULT 'rw,sync,no_subtree_check',
			created_at DATETIME DEFAULT CURRENT_TIMESTAMP
		)`,
		`CREATE TABLE IF NOT EXISTS smb_shares (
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
		)`,
	}
	
	for _, query := range queries {
		if _, err := db.Conn.Exec(query); err != nil {
			panic("Failed to create table: " + err.Error())
		}
	}
}

func TestGroupOperations(t *testing.T) {
	// Test CreateGroup
	id, err := db.CreateGroup("test-group", "Test group description")
	if err != nil {
		t.Fatalf("Failed to create group: %v", err)
	}
	if id == 0 {
		t.Fatal("Expected non-zero group ID")
	}

	// Test ListGroups
	groups, err := db.ListGroups()
	if err != nil {
		t.Fatalf("Failed to list groups: %v", err)
	}
	if len(groups) != 1 {
		t.Fatalf("Expected 1 group, got %d", len(groups))
	}
	if groups[0].Name != "test-group" {
		t.Fatalf("Expected group name 'test-group', got '%s'", groups[0].Name)
	}
	if groups[0].Description != "Test group description" {
		t.Fatalf("Expected description 'Test group description', got '%s'", groups[0].Description)
	}

	// Test duplicate group creation (should fail)
	_, err = db.CreateGroup("test-group", "Duplicate")
	if err == nil {
		t.Fatal("Expected error when creating duplicate group")
	}
}

func TestGroupMemberOperations(t *testing.T) {
	// Create a group first
	groupID, err := db.CreateGroup("member-test-group", "Group for member testing")
	if err != nil {
		t.Fatalf("Failed to create group: %v", err)
	}

	// Create a test user
	_, err = db.Conn.Exec("INSERT INTO users(username, password_hash) VALUES(?, ?)", "testuser", "hashedpassword")
	if err != nil {
		t.Fatalf("Failed to create test user: %v", err)
	}

	var userID int64
	err = db.Conn.QueryRow("SELECT id FROM users WHERE username = ?", "testuser").Scan(&userID)
	if err != nil {
		t.Fatalf("Failed to get user ID: %v", err)
	}

	// Test AddGroupMember
	err = db.AddGroupMember(groupID, userID)
	if err != nil {
		t.Fatalf("Failed to add group member: %v", err)
	}

	// Test ListGroupMembers
	members, err := db.ListGroupMembers(groupID)
	if err != nil {
		t.Fatalf("Failed to list group members: %v", err)
	}
	if len(members) != 1 {
		t.Fatalf("Expected 1 member, got %d", len(members))
	}
	if members[0].Username != "testuser" {
		t.Fatalf("Expected username 'testuser', got '%s'", members[0].Username)
	}

	// Test RemoveGroupMember
	err = db.RemoveGroupMember(groupID, userID)
	if err != nil {
		t.Fatalf("Failed to remove group member: %v", err)
	}

	// Verify member was removed
	members, err = db.ListGroupMembers(groupID)
	if err != nil {
		t.Fatalf("Failed to list group members after removal: %v", err)
	}
	if len(members) != 0 {
		t.Fatalf("Expected 0 members after removal, got %d", len(members))
	}
}

func TestNFSShareOperations(t *testing.T) {
	// Test CreateNFSShare
	id, err := db.CreateNFSShare(1, "192.168.1.0/24", "rw,sync,no_subtree_check")
	if err != nil {
		t.Fatalf("Failed to create NFS share: %v", err)
	}
	if id == 0 {
		t.Fatal("Expected non-zero NFS share ID")
	}

	// Test ListNFSShares
	shares, err := db.ListNFSShares()
	if err != nil {
		t.Fatalf("Failed to list NFS shares: %v", err)
	}
	if len(shares) != 1 {
		t.Fatalf("Expected 1 NFS share, got %d", len(shares))
	}
	if shares[0].ShareID != 1 {
		t.Fatalf("Expected share ID 1, got %d", shares[0].ShareID)
	}
	if shares[0].ClientSpec != "192.168.1.0/24" {
		t.Fatalf("Expected client spec '192.168.1.0/24', got '%s'", shares[0].ClientSpec)
	}
	if !shares[0].Enabled {
		t.Fatal("Expected NFS share to be enabled by default")
	}

	// Test UpdateNFSShare
	err = db.UpdateNFSShare(id, false, "*", "ro,sync")
	if err != nil {
		t.Fatalf("Failed to update NFS share: %v", err)
	}

	// Verify update
	shares, err = db.ListNFSShares()
	if err != nil {
		t.Fatalf("Failed to list NFS shares after update: %v", err)
	}
	if shares[0].Enabled {
		t.Fatal("Expected NFS share to be disabled after update")
	}
	if shares[0].ClientSpec != "*" {
		t.Fatalf("Expected client spec '*', got '%s'", shares[0].ClientSpec)
	}
	if shares[0].Options != "ro,sync" {
		t.Fatalf("Expected options 'ro,sync', got '%s'", shares[0].Options)
	}

	// Test DeleteNFSShare
	err = db.DeleteNFSShare(id)
	if err != nil {
		t.Fatalf("Failed to delete NFS share: %v", err)
	}

	// Verify deletion
	shares, err = db.ListNFSShares()
	if err != nil {
		t.Fatalf("Failed to list NFS shares after deletion: %v", err)
	}
	if len(shares) != 0 {
		t.Fatalf("Expected 0 NFS shares after deletion, got %d", len(shares))
	}
}

func TestSMBShareOperations(t *testing.T) {
	// Test CreateSMBShare
	id, err := db.CreateSMBShare(1, "test-share", "Test SMB share", "user1,user2", true, false, false)
	if err != nil {
		t.Fatalf("Failed to create SMB share: %v", err)
	}
	if id == 0 {
		t.Fatal("Expected non-zero SMB share ID")
	}

	// Test ListSMBShares
	shares, err := db.ListSMBShares()
	if err != nil {
		t.Fatalf("Failed to list SMB shares: %v", err)
	}
	if len(shares) != 1 {
		t.Fatalf("Expected 1 SMB share, got %d", len(shares))
	}
	if shares[0].ShareName != "test-share" {
		t.Fatalf("Expected share name 'test-share', got '%s'", shares[0].ShareName)
	}
	if shares[0].Comment != "Test SMB share" {
		t.Fatalf("Expected comment 'Test SMB share', got '%s'", shares[0].Comment)
	}
	if !shares[0].Enabled {
		t.Fatal("Expected SMB share to be enabled by default")
	}
	if !shares[0].Browseable {
		t.Fatal("Expected SMB share to be browseable")
	}
	if shares[0].ReadOnly {
		t.Fatal("Expected SMB share to not be read-only")
	}

	// Test UpdateSMBShare
	err = db.UpdateSMBShare(id, false, "Updated comment", "admin", false, true, true)
	if err != nil {
		t.Fatalf("Failed to update SMB share: %v", err)
	}

	// Verify update
	shares, err = db.ListSMBShares()
	if err != nil {
		t.Fatalf("Failed to list SMB shares after update: %v", err)
	}
	if shares[0].Enabled {
		t.Fatal("Expected SMB share to be disabled after update")
	}
	if shares[0].Comment != "Updated comment" {
		t.Fatalf("Expected comment 'Updated comment', got '%s'", shares[0].Comment)
	}
	if shares[0].Browseable {
		t.Fatal("Expected SMB share to not be browseable after update")
	}
	if !shares[0].ReadOnly {
		t.Fatal("Expected SMB share to be read-only after update")
	}
	if !shares[0].GuestOK {
		t.Fatal("Expected SMB share to allow guest access after update")
	}

	// Test DeleteSMBShare
	err = db.DeleteSMBShare(id)
	if err != nil {
		t.Fatalf("Failed to delete SMB share: %v", err)
	}

	// Verify deletion
	shares, err = db.ListSMBShares()
	if err != nil {
		t.Fatalf("Failed to list SMB shares after deletion: %v", err)
	}
	if len(shares) != 0 {
		t.Fatalf("Expected 0 SMB shares after deletion, got %d", len(shares))
	}
}