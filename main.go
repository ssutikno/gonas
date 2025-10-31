package main

import (
	"fmt"
	"log"
	"net/http"
	"os"
	"os/exec"
	"path/filepath"
	"strings"

	"gonas/internal/db"
)

// System initialization function
func initializeSystemConfiguration() error {
	log.Println("🔍 Checking system requirements...")
	
	// Check if running with sufficient privileges
	if !isRunningWithSufficientPrivileges() {
		return fmt.Errorf("insufficient privileges - please run with sudo for full system integration")
	}
	
	// 1. Check and install required packages
	if err := checkAndInstallRequiredPackages(); err != nil {
		log.Printf("⚠️  Package check failed: %v", err)
	}
	
	// 2. Create required system users
	if err := createSystemUsers(); err != nil {
		log.Printf("⚠️  User creation failed: %v", err)
	}
	
	// 3. Initialize directory structure
	if err := initializeDirectoryStructure(); err != nil {
		log.Printf("⚠️  Directory initialization failed: %v", err)
	}
	
	// 4. Configure NFS
	if err := initializeNFSConfiguration(); err != nil {
		log.Printf("⚠️  NFS configuration failed: %v", err)
	}
	
	// 5. Configure SMB
	if err := initializeSMBConfiguration(); err != nil {
		log.Printf("⚠️  SMB configuration failed: %v", err)
	}
	
	// 6. Set up system services
	if err := initializeSystemServices(); err != nil {
		log.Printf("⚠️  Service initialization failed: %v", err)
	}
	
	// 7. Apply initial system sync
	if err := performInitialSystemSync(); err != nil {
		log.Printf("⚠️  Initial system sync failed: %v", err)
	}
	
	return nil
}

// Check if running with sufficient privileges (sudo or root)
func isRunningWithSufficientPrivileges() bool {
	// Check if we can write to system directories
	testPaths := []string{
		"/etc/exports.d",
		"/etc/samba/smb.conf.d",
	}
	
	for _, path := range testPaths {
		if err := os.MkdirAll(path, 0755); err != nil {
			return false
		}
	}
	
	return true
}

// Check and install required packages
func checkAndInstallRequiredPackages() error {
	log.Println("📦 Checking required packages...")
	
	requiredPackages := map[string]string{
		"nfs-kernel-server": "NFS server",
		"samba":            "SMB/CIFS server", 
		"smbclient":        "SMB client tools",
	}
	
	// Check if packages are installed
	for pkg, description := range requiredPackages {
		if !isPackageInstalled(pkg) {
			log.Printf("📦 Installing %s (%s)...", pkg, description)
			if err := installPackage(pkg); err != nil {
				log.Printf("⚠️  Failed to install %s: %v", pkg, err)
			} else {
				log.Printf("✅ %s installed successfully", pkg)
			}
		} else {
			log.Printf("✅ %s is already installed", pkg)
		}
	}
	
	return nil
}

// Check if a package is installed
func isPackageInstalled(packageName string) bool {
	cmd := exec.Command("dpkg", "-l", packageName)
	err := cmd.Run()
	return err == nil
}

// Install a package using apt
func installPackage(packageName string) error {
	cmd := exec.Command("apt-get", "install", "-y", packageName)
	return cmd.Run()
}

// Create required system users
func createSystemUsers() error {
	log.Println("👥 Setting up system users...")
	
	users := []struct {
		username string
		password string
	}{
		{"admin", "admin123"},
		{"john", "admin123"},
		{"jane", "admin123"},
		{"media_user", "admin123"},
	}
	
	for _, user := range users {
		// Create system user if doesn't exist
		if !userExists(user.username) {
			if err := createUser(user.username); err != nil {
				log.Printf("⚠️  Failed to create user %s: %v", user.username, err)
				continue
			}
			log.Printf("✅ Created system user: %s", user.username)
		}
		
		// Set SMB password
		if err := setSMBPassword(user.username, user.password); err != nil {
			log.Printf("⚠️  Failed to set SMB password for %s: %v", user.username, err)
		} else {
			log.Printf("✅ Set SMB password for: %s", user.username)
		}
	}
	
	return nil
}

// Check if user exists
func userExists(username string) bool {
	cmd := exec.Command("id", username)
	err := cmd.Run()
	return err == nil
}

// Create a system user
func createUser(username string) error {
	cmd := exec.Command("useradd", "-m", "-s", "/bin/bash", username)
	return cmd.Run()
}

// Set SMB password for user
func setSMBPassword(username, password string) error {
	cmd := exec.Command("smbpasswd", "-s", "-a", username)
	cmd.Stdin = strings.NewReader(password + "\n" + password + "\n")
	return cmd.Run()
}

// Initialize directory structure
func initializeDirectoryStructure() error {
	log.Println("📁 Setting up directory structure...")
	
	// Create base directories
	baseDirs := []string{
		"./data",
		"./documents",
		"./media", 
		"./docs",
		"/srv/nfs",
		"/etc/exports.d",
		"/etc/samba/smb.conf.d",
	}
	
	for _, dir := range baseDirs {
		if err := os.MkdirAll(dir, 0755); err != nil {
			log.Printf("⚠️  Failed to create directory %s: %v", dir, err)
		} else {
			log.Printf("✅ Created directory: %s", dir)
		}
	}
	
	// Set proper permissions on shared directories
	sharedDirs := []string{"./documents", "./media", "./docs"}
	for _, dir := range sharedDirs {
		if err := os.Chmod(dir, 0755); err != nil {
			log.Printf("⚠️  Failed to set permissions on %s: %v", dir, err)
		}
	}
	
	return nil
}

// Initialize NFS configuration
func initializeNFSConfiguration() error {
	log.Println("🗂️  Setting up NFS configuration...")
	
	// Ensure NFS export directory exists
	exportDir := "/etc/exports.d"
	if err := os.MkdirAll(exportDir, 0755); err != nil {
		return fmt.Errorf("failed to create NFS export directory: %v", err)
	}
	
	// Create basic NFS exports file if it doesn't exist
	exportFile := filepath.Join(exportDir, "gonas.exports")
	if _, err := os.Stat(exportFile); os.IsNotExist(err) {
		basicExports := `# GoNAS Generated NFS Exports
# Generated automatically - do not edit manually
`
		if err := os.WriteFile(exportFile, []byte(basicExports), 0644); err != nil {
			log.Printf("⚠️  Failed to create basic NFS exports: %v", err)
		} else {
			log.Println("✅ Created basic NFS exports file")
		}
	}
	
	return nil
}

// Initialize SMB configuration
func initializeSMBConfiguration() error {
	log.Println("💾 Setting up SMB configuration...")
	
	// Ensure SMB config directory exists
	configDir := "/etc/samba/smb.conf.d"
	if err := os.MkdirAll(configDir, 0755); err != nil {
		return fmt.Errorf("failed to create SMB config directory: %v", err)
	}
	
	// Create basic SMB config file if it doesn't exist
	configFile := filepath.Join(configDir, "gonas.conf")
	if _, err := os.Stat(configFile); os.IsNotExist(err) {
		basicConfig := `# GoNAS Generated SMB Configuration
# Generated automatically - do not edit manually
`
		if err := os.WriteFile(configFile, []byte(basicConfig), 0644); err != nil {
			log.Printf("⚠️  Failed to create basic SMB config: %v", err)
		} else {
			log.Println("✅ Created basic SMB config file")
		}
	}
	
	// Ensure main SMB config includes our directory
	return ensureSMBInclude()
}

// Ensure SMB main config includes our directory
func ensureSMBInclude() error {
	mainConfigPath := "/etc/samba/smb.conf"
	includeStatement := "include = /etc/samba/smb.conf.d/*.conf"
	
	// Read current config
	content, err := os.ReadFile(mainConfigPath)
	if err != nil {
		log.Printf("⚠️  Could not read main SMB config: %v", err)
		return err
	}
	
	// Check if include already exists
	if strings.Contains(string(content), includeStatement) {
		log.Println("✅ SMB include statement already exists")
		return nil
	}
	
	// Add include statement to global section
	configStr := string(content)
	globalSectionEnd := strings.Index(configStr, "\n[")
	if globalSectionEnd == -1 {
		// Append to end if no other sections found
		configStr += "\n   " + includeStatement + "\n"
	} else {
		// Insert before first non-global section
		configStr = configStr[:globalSectionEnd] + "\n   " + includeStatement + configStr[globalSectionEnd:]
	}
	
	// Write back the modified config
	if err := os.WriteFile(mainConfigPath, []byte(configStr), 0644); err != nil {
		log.Printf("⚠️  Failed to update main SMB config: %v", err)
		return err
	}
	
	log.Println("✅ Added SMB include statement to main config")
	return nil
}

// Initialize system services
func initializeSystemServices() error {
	log.Println("🔧 Setting up system services...")
	
	services := []string{"nfs-kernel-server", "smbd", "nmbd"}
	
	for _, service := range services {
		// Enable service
		if err := exec.Command("systemctl", "enable", service).Run(); err != nil {
			log.Printf("⚠️  Failed to enable %s: %v", service, err)
		}
		
		// Start service
		if err := exec.Command("systemctl", "start", service).Run(); err != nil {
			log.Printf("⚠️  Failed to start %s: %v", service, err)
		} else {
			log.Printf("✅ Started service: %s", service)
		}
	}
	
	return nil
}

// Perform initial system sync
func performInitialSystemSync() error {
	log.Println("🔄 Performing initial system synchronization...")
	
	// This will be called after the database is initialized
	// For now, just ensure the services are reloaded
	services := []string{"nfs-kernel-server", "smbd"}
	
	for _, service := range services {
		if err := exec.Command("systemctl", "reload", service).Run(); err != nil {
			log.Printf("⚠️  Failed to reload %s: %v", service, err)
		}
	}
	
	// Apply NFS exports
	if err := exec.Command("exportfs", "-ra").Run(); err != nil {
		log.Printf("⚠️  Failed to apply NFS exports: %v", err)
	} else {
		log.Println("✅ Applied NFS exports")
	}
	
	return nil
}

func main() {
	log.Println("🚀 Starting GoNAS - Network Attached Storage Management System")
	
	// System initialization and configuration check
	log.Println("🔧 Initializing system configuration...")
	if err := initializeSystemConfiguration(); err != nil {
		log.Printf("❌ System initialization failed: %v", err)
		log.Println("⚠️  GoNAS will continue but some features may not work properly")
	} else {
		log.Println("✅ System configuration initialized successfully")
	}

	// initialize DB (best effort)
	dbPath := "data/gonas.db"
	if env := os.Getenv("GONAS_DB"); env != "" {
		dbPath = env
	}
	if err := db.Init(dbPath); err != nil {
		log.Printf("warning: could not open DB (%s): %v", dbPath, err)
	} else {
		defer db.Close()
		log.Println("✅ Database initialized successfully")
	}

	mux := http.NewServeMux()
	// serve static site from ./web
	mux.Handle("/", http.FileServer(http.Dir("./web")))

	// simple health endpoint
	mux.HandleFunc("/api/v1/health", func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "application/json")
		w.Write([]byte(`{"status":"ok"}`))
	})

	// Authentication handlers
	mux.HandleFunc("/api/v1/login", handleLogin)   // POST
	mux.HandleFunc("/api/v1/logout", handleLogout) // POST
	mux.HandleFunc("/api/v1/me", handleMe)         // GET

	// User management handlers
	mux.HandleFunc("/api/v1/users", handleUsers)       // GET, POST
	mux.HandleFunc("/api/v1/users/", handleUserByID)   // PUT, DELETE

	// Storage pool handlers
	mux.HandleFunc("/api/v1/storage-pools", handleStoragePools)       // GET, POST
	mux.HandleFunc("/api/v1/storage-pools/", handleStoragePoolByID)   // DELETE

	// Shared folder handlers
	mux.HandleFunc("/api/v1/shared-folders", handleSharedFolders)     // GET, POST
	mux.HandleFunc("/api/v1/shared-folders/", handleSharedFolderByID) // DELETE

	// Permission handlers
	mux.HandleFunc("/api/v1/permissions", handlePermissions) // POST, DELETE

	// group handlers
	mux.HandleFunc("/api/v1/groups", handleGroups) // GET, POST
	// group members and member operations
	mux.HandleFunc("/api/v1/groups/", handleGroupSubroutes) // e.g. /api/v1/groups/{id}/members

	// NFS share handlers
	mux.HandleFunc("/api/v1/nfs", handleNFSShares)     // GET, POST
	mux.HandleFunc("/api/v1/nfs/", handleNFSShareByID) // PUT, DELETE

	// SMB share handlers
	mux.HandleFunc("/api/v1/smb", handleSMBShares)     // GET, POST
	mux.HandleFunc("/api/v1/smb/", handleSMBShareByID) // PUT, DELETE

	// System sync handlers
	mux.HandleFunc("/api/v1/system/sync", handleSystemSync)     // POST
	mux.HandleFunc("/api/v1/system/nfs-exports", handleNFSExports) // GET
	mux.HandleFunc("/api/v1/system/smb-config", handleSMBConfig)   // GET

	addr := ":8080"
	log.Println("🌐 Starting GoNAS web server...")
	log.Printf("✅ GoNAS is ready! Access the web interface at: http://localhost%s", addr)
	log.Println("🔗 Available services:")
	log.Println("   📱 Web Interface: http://localhost:8080")
	log.Println("   🗂️  NFS Shares: Use 'showmount -e localhost' to view")
	log.Println("   💾 SMB Shares: Use 'smbclient -L localhost -N' to view")
	log.Println("🎯 System integration active - changes in web interface will update system services")
	
	if err := http.ListenAndServe(addr, mux); err != nil {
		log.Fatal(err)
	}
}
