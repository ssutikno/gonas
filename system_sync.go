package main

import (
	"fmt"
	"os"
	"os/exec"
	"path/filepath"
	"text/template"

	"gonas/internal/db"
)

// NFSExportConfig represents an NFS export configuration
type NFSExportConfig struct {
	Path        string
	ClientSpec  string
	Options     string
	ShareName   string
	Enabled     bool
}

// SMBShareConfig represents an SMB share configuration
type SMBShareConfig struct {
	ShareName   string
	Path        string
	Comment     string
	Browseable  bool
	ReadOnly    bool
	GuestOK     bool
	ValidUsers  string
	Enabled     bool
}

// NFSConfig holds all NFS export configurations
type NFSConfig struct {
	Exports []NFSExportConfig
}

// SMBConfig holds all SMB share configurations
type SMBConfig struct {
	Shares []SMBShareConfig
}

// Generate NFS exports configuration
func generateNFSConfig() (*NFSConfig, error) {
	shares, err := db.ListNFSShares()
	if err != nil {
		return nil, fmt.Errorf("failed to list NFS shares: %v", err)
	}

	config := &NFSConfig{
		Exports: make([]NFSExportConfig, 0, len(shares)),
	}

	for _, share := range shares {
		if !share.Enabled {
			continue // Skip disabled shares
		}

		// Get the shared folder details
		sharedFolder, err := db.GetSharedFolder(share.ShareID)
		if err != nil {
			fmt.Printf("Warning: Could not get shared folder %d: %v\n", share.ShareID, err)
			continue
		}

		// Get the storage pool path
		poolPath, err := db.GetStoragePoolPath(sharedFolder.PoolID)
		if err != nil {
			fmt.Printf("Warning: Could not get storage pool path for pool %d: %v\n", sharedFolder.PoolID, err)
			continue
		}

		// Construct the full path
		fullPath := filepath.Join(poolPath, sharedFolder.RelativePath)

		export := NFSExportConfig{
			Path:       fullPath,
			ClientSpec: share.ClientSpec,
			Options:    share.Options,
			ShareName:  sharedFolder.Name,
			Enabled:    share.Enabled,
		}

		config.Exports = append(config.Exports, export)
	}

	return config, nil
}

// Generate SMB shares configuration
func generateSMBConfig() (*SMBConfig, error) {
	shares, err := db.ListSMBShares()
	if err != nil {
		return nil, fmt.Errorf("failed to list SMB shares: %v", err)
	}

	config := &SMBConfig{
		Shares: make([]SMBShareConfig, 0, len(shares)),
	}

	for _, share := range shares {
		if !share.Enabled {
			continue // Skip disabled shares
		}

		// Get the shared folder details
		sharedFolder, err := db.GetSharedFolder(share.ShareID)
		if err != nil {
			fmt.Printf("Warning: Could not get shared folder %d: %v\n", share.ShareID, err)
			continue
		}

		// Get the storage pool path
		poolPath, err := db.GetStoragePoolPath(sharedFolder.PoolID)
		if err != nil {
			fmt.Printf("Warning: Could not get storage pool path for pool %d: %v\n", sharedFolder.PoolID, err)
			continue
		}

		// Construct the full path
		fullPath := filepath.Join(poolPath, sharedFolder.RelativePath)

		smbShare := SMBShareConfig{
			ShareName:  share.ShareName,
			Path:       fullPath,
			Comment:    share.Comment,
			Browseable: share.Browseable,
			ReadOnly:   share.ReadOnly,
			GuestOK:    share.GuestOK,
			ValidUsers: share.ValidUsers,
			Enabled:    share.Enabled,
		}

		config.Shares = append(config.Shares, smbShare)
	}

	return config, nil
}

// Write NFS exports file
func writeNFSExports(config *NFSConfig, exportPath string) error {
	const nfsTemplate = `# GoNAS Generated NFS Exports
# Generated automatically - do not edit manually
# To apply changes: sudo exportfs -ra

{{range .Exports}}{{.Path}} {{.ClientSpec}}({{.Options}})
{{end}}`

	tmpl, err := template.New("nfs").Parse(nfsTemplate)
	if err != nil {
		return fmt.Errorf("failed to parse NFS template: %v", err)
	}

	// Ensure directory exists
	dir := filepath.Dir(exportPath)
	if err := os.MkdirAll(dir, 0755); err != nil {
		return fmt.Errorf("failed to create directory %s: %v", dir, err)
	}

	file, err := os.Create(exportPath)
	if err != nil {
		return fmt.Errorf("failed to create NFS exports file: %v", err)
	}
	defer file.Close()

	if err := tmpl.Execute(file, config); err != nil {
		return fmt.Errorf("failed to write NFS exports: %v", err)
	}

	return nil
}

// Write SMB configuration file
func writeSMBConfig(config *SMBConfig, configPath string) error {
	const smbTemplate = `# GoNAS Generated SMB Configuration
# Generated automatically - do not edit manually
# Include this file in your main smb.conf with: include = {{.ConfigPath}}

{{range .Shares}}
[{{.ShareName}}]
    path = {{.Path}}
    comment = {{.Comment}}
    browseable = {{if .Browseable}}yes{{else}}no{{end}}
    read only = {{if .ReadOnly}}yes{{else}}no{{end}}
    guest ok = {{if .GuestOK}}yes{{else}}no{{end}}
{{if .ValidUsers}}    valid users = {{.ValidUsers}}{{end}}
    create mask = 0664
    directory mask = 0775
{{end}}`

	tmpl, err := template.New("smb").Parse(smbTemplate)
	if err != nil {
		return fmt.Errorf("failed to parse SMB template: %v", err)
	}

	// Ensure directory exists
	dir := filepath.Dir(configPath)
	if err := os.MkdirAll(dir, 0755); err != nil {
		return fmt.Errorf("failed to create directory %s: %v", dir, err)
	}

	file, err := os.Create(configPath)
	if err != nil {
		return fmt.Errorf("failed to create SMB config file: %v", err)
	}
	defer file.Close()

	data := struct {
		ConfigPath string
		Shares     []SMBShareConfig
	}{
		ConfigPath: configPath,
		Shares:     config.Shares,
	}

	if err := tmpl.Execute(file, data); err != nil {
		return fmt.Errorf("failed to write SMB config: %v", err)
	}

	return nil
}

// Apply NFS configuration to the system
func applyNFSConfig() error {
	// Check if NFS server is installed
	if !isNFSInstalled() {
		return fmt.Errorf("NFS server is not installed. Please install nfs-kernel-server (Debian/Ubuntu) or nfs-utils (RHEL/CentOS)")
	}

	// Generate configuration
	config, err := generateNFSConfig()
	if err != nil {
		return fmt.Errorf("failed to generate NFS config: %v", err)
	}

	// Write exports file
	exportPath := "/etc/exports.d/gonas.exports"
	if err := writeNFSExports(config, exportPath); err != nil {
		return fmt.Errorf("failed to write NFS exports: %v", err)
	}

	// Reload NFS exports
	cmd := exec.Command("sudo", "exportfs", "-ra")
	if output, err := cmd.CombinedOutput(); err != nil {
		return fmt.Errorf("failed to reload NFS exports: %v, output: %s", err, string(output))
	}

	// Ensure NFS server is running
	if err := ensureNFSRunning(); err != nil {
		return fmt.Errorf("failed to ensure NFS server is running: %v", err)
	}

	fmt.Printf("NFS configuration applied successfully. Exports written to %s\n", exportPath)
	return nil
}

// Apply SMB configuration to the system
func applySMBConfig() error {
	// Check if Samba is installed
	if !isSambaInstalled() {
		return fmt.Errorf("Samba is not installed. Please install samba package")
	}

	// Generate configuration
	config, err := generateSMBConfig()
	if err != nil {
		return fmt.Errorf("failed to generate SMB config: %v", err)
	}

	// Write SMB config file
	configPath := "/etc/samba/smb.conf.d/gonas.conf"
	if err := writeSMBConfig(config, configPath); err != nil {
		return fmt.Errorf("failed to write SMB config: %v", err)
	}

	// Test Samba configuration
	cmd := exec.Command("sudo", "testparm", "-s")
	if output, err := cmd.CombinedOutput(); err != nil {
		fmt.Printf("Warning: Samba configuration test failed: %v, output: %s\n", err, string(output))
	}

	// Reload Samba configuration
	if err := reloadSambaConfig(); err != nil {
		return fmt.Errorf("failed to reload Samba config: %v", err)
	}

	// Ensure Samba services are running
	if err := ensureSambaRunning(); err != nil {
		return fmt.Errorf("failed to ensure Samba is running: %v", err)
	}

	fmt.Printf("SMB configuration applied successfully. Config written to %s\n", configPath)
	return nil
}

// Check if NFS server is installed
func isNFSInstalled() bool {
	// Check for nfs-kernel-server (Debian/Ubuntu)
	if _, err := exec.LookPath("exportfs"); err == nil {
		return true
	}
	// Check for nfs-utils (RHEL/CentOS)
	if _, err := os.Stat("/usr/sbin/exportfs"); err == nil {
		return true
	}
	return false
}

// Check if Samba is installed
func isSambaInstalled() bool {
	if _, err := exec.LookPath("smbd"); err == nil {
		return true
	}
	if _, err := os.Stat("/usr/sbin/smbd"); err == nil {
		return true
	}
	return false
}

// Ensure NFS server is running
func ensureNFSRunning() error {
	// Try systemctl first (systemd systems)
	cmd := exec.Command("sudo", "systemctl", "is-active", "nfs-server")
	if err := cmd.Run(); err != nil {
		// Try to start the service
		startCmd := exec.Command("sudo", "systemctl", "start", "nfs-server")
		if err := startCmd.Run(); err != nil {
			// Try alternative service names
			services := []string{"nfs-kernel-server", "nfs"}
			for _, service := range services {
				startCmd := exec.Command("sudo", "systemctl", "start", service)
				if err := startCmd.Run(); err == nil {
					return nil
				}
			}
			return fmt.Errorf("failed to start NFS service")
		}
	}
	return nil
}

// Ensure Samba services are running
func ensureSambaRunning() error {
	services := []string{"smbd", "nmbd"}
	
	for _, service := range services {
		// Check if service is active
		cmd := exec.Command("sudo", "systemctl", "is-active", service)
		if err := cmd.Run(); err != nil {
			// Try to start the service
			startCmd := exec.Command("sudo", "systemctl", "start", service)
			if err := startCmd.Run(); err != nil {
				fmt.Printf("Warning: failed to start %s service: %v\n", service, err)
			}
		}
	}
	return nil
}

// Reload Samba configuration
func reloadSambaConfig() error {
	// Try to reload smbd
	cmd := exec.Command("sudo", "systemctl", "reload", "smbd")
	if err := cmd.Run(); err != nil {
		// If reload fails, try restart
		restartCmd := exec.Command("sudo", "systemctl", "restart", "smbd")
		if err := restartCmd.Run(); err != nil {
			return fmt.Errorf("failed to reload/restart smbd: %v", err)
		}
	}
	
	// Reload nmbd as well
	cmd = exec.Command("sudo", "systemctl", "reload", "nmbd")
	if err := cmd.Run(); err != nil {
		// If reload fails, try restart
		restartCmd := exec.Command("sudo", "systemctl", "restart", "nmbd")
		if err := restartCmd.Run(); err != nil {
			fmt.Printf("Warning: failed to reload/restart nmbd: %v\n", err)
		}
	}
	
	return nil
}

// Create directories for shared folders
func createSharedDirectories() error {
	folders, err := db.ListSharedFolders()
	if err != nil {
		return fmt.Errorf("failed to list shared folders: %v", err)
	}

	for _, folder := range folders {
		// Get storage pool path
		poolPath, err := db.GetStoragePoolPath(folder.PoolID)
		if err != nil {
			fmt.Printf("Warning: Could not get storage pool path for pool %d: %v\n", folder.PoolID, err)
			continue
		}

		// Create the full directory path
		fullPath := filepath.Join(poolPath, folder.RelativePath)
		if err := os.MkdirAll(fullPath, 0755); err != nil {
			fmt.Printf("Warning: Could not create directory %s: %v\n", fullPath, err)
			continue
		}

		fmt.Printf("Created directory: %s\n", fullPath)
	}

	return nil
}

// Get system service status
func getServiceStatus() map[string]interface{} {
	status := map[string]interface{}{
		"nfs_installed":    isNFSInstalled(),
		"samba_installed":  isSambaInstalled(),
		"nfs_running":      false,
		"smbd_running":     false,
		"nmbd_running":     false,
	}

	// Check NFS status
	if status["nfs_installed"].(bool) {
		services := []string{"nfs-server", "nfs-kernel-server", "nfs"}
		for _, service := range services {
			cmd := exec.Command("systemctl", "is-active", service)
			if err := cmd.Run(); err == nil {
				status["nfs_running"] = true
				break
			}
		}
	}

	// Check Samba status
	if status["samba_installed"].(bool) {
		cmd := exec.Command("systemctl", "is-active", "smbd")
		if err := cmd.Run(); err == nil {
			status["smbd_running"] = true
		}

		cmd = exec.Command("systemctl", "is-active", "nmbd")
		if err := cmd.Run(); err == nil {
			status["nmbd_running"] = true
		}
	}

	return status
}

// Generate installation commands for missing services
func getInstallationCommands() map[string]string {
	commands := map[string]string{}

	// Detect OS and provide appropriate commands
	if _, err := os.Stat("/etc/debian_version"); err == nil {
		// Debian/Ubuntu
		commands["nfs"] = "sudo apt update && sudo apt install -y nfs-kernel-server"
		commands["samba"] = "sudo apt update && sudo apt install -y samba"
	} else if _, err := os.Stat("/etc/redhat-release"); err == nil {
		// RHEL/CentOS/Fedora
		commands["nfs"] = "sudo dnf install -y nfs-utils"
		commands["samba"] = "sudo dnf install -y samba"
	} else if _, err := os.Stat("/etc/arch-release"); err == nil {
		// Arch Linux
		commands["nfs"] = "sudo pacman -S nfs-utils"
		commands["samba"] = "sudo pacman -S samba"
	} else {
		// Generic
		commands["nfs"] = "Install nfs-utils or nfs-kernel-server package"
		commands["samba"] = "Install samba package"
	}

	return commands
}