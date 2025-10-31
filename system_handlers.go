package main

import (
	"encoding/json"
	"net/http"
)

// Handle system configuration sync operations
func handleSystemSync(w http.ResponseWriter, r *http.Request) {
	user := getCurrentUser(r)
	if user == nil || !user.IsAdmin {
		http.Error(w, "forbidden", http.StatusForbidden)
		return
	}

	switch r.Method {
	case http.MethodGet:
		// Get system status
		status := getServiceStatus()
		installCommands := getInstallationCommands()
		
		response := map[string]interface{}{
			"status":           status,
			"install_commands": installCommands,
		}
		writeJSON(w, response)
		
	case http.MethodPost:
		// Apply configuration
		var payload struct {
			Service string `json:"service"`
			Action  string `json:"action"`
		}
		
		if err := json.NewDecoder(r.Body).Decode(&payload); err != nil {
			http.Error(w, "invalid json", http.StatusBadRequest)
			return
		}
		
		var err error
		result := map[string]interface{}{"status": "ok"}
		
		switch payload.Action {
		case "apply_nfs":
			if err = applyNFSConfig(); err != nil {
				result["error"] = err.Error()
				result["status"] = "error"
			} else {
				result["message"] = "NFS configuration applied successfully"
			}
			
		case "apply_smb":
			if err = applySMBConfig(); err != nil {
				result["error"] = err.Error()
				result["status"] = "error"
			} else {
				result["message"] = "SMB configuration applied successfully"
			}
			
		case "create_directories":
			if err = createSharedDirectories(); err != nil {
				result["error"] = err.Error()
				result["status"] = "error"
			} else {
				result["message"] = "Shared directories created successfully"
			}
			
		case "apply_all":
			// Apply all configurations
			errors := []string{}
			
			// Create directories first
			if err := createSharedDirectories(); err != nil {
				errors = append(errors, "Directory creation: "+err.Error())
			}
			
			// Apply NFS config
			if err := applyNFSConfig(); err != nil {
				errors = append(errors, "NFS: "+err.Error())
			}
			
			// Apply SMB config
			if err := applySMBConfig(); err != nil {
				errors = append(errors, "SMB: "+err.Error())
			}
			
			if len(errors) > 0 {
				result["status"] = "partial"
				result["errors"] = errors
				result["message"] = "Some configurations applied with errors"
			} else {
				result["message"] = "All configurations applied successfully"
			}
			
		default:
			http.Error(w, "invalid action", http.StatusBadRequest)
			return
		}
		
		writeJSON(w, result)
		
	default:
		http.Error(w, "method not allowed", http.StatusMethodNotAllowed)
	}
}

// Handle NFS exports generation and preview
func handleNFSExports(w http.ResponseWriter, r *http.Request) {
	user := getCurrentUser(r)
	if user == nil || !user.IsAdmin {
		http.Error(w, "forbidden", http.StatusForbidden)
		return
	}
	
	if r.Method != http.MethodGet {
		http.Error(w, "method not allowed", http.StatusMethodNotAllowed)
		return
	}
	
	config, err := generateNFSConfig()
	if err != nil {
		http.Error(w, err.Error(), http.StatusInternalServerError)
		return
	}
	
	response := map[string]interface{}{
		"exports": config.Exports,
		"count":   len(config.Exports),
	}
	
	writeJSON(w, response)
}

// Handle SMB configuration generation and preview
func handleSMBConfig(w http.ResponseWriter, r *http.Request) {
	user := getCurrentUser(r)
	if user == nil || !user.IsAdmin {
		http.Error(w, "forbidden", http.StatusForbidden)
		return
	}
	
	if r.Method != http.MethodGet {
		http.Error(w, "method not allowed", http.StatusMethodNotAllowed)
		return
	}
	
	config, err := generateSMBConfig()
	if err != nil {
		http.Error(w, err.Error(), http.StatusInternalServerError)
		return
	}
	
	response := map[string]interface{}{
		"shares": config.Shares,
		"count":  len(config.Shares),
	}
	
	writeJSON(w, response)
}