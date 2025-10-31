package main

import (
	"flag"
	"fmt"
	"log"
	"os"
	"path/filepath"

	"gonas/internal/db"
)

func main() {
	dbPath := flag.String("db", "data/gonas.db", "path to sqlite db file")
	nfsExport := flag.String("nfs-export", "/etc/exports.d/gonas.exports", "path to NFS exports file")
	smbConf := flag.String("smb-conf", "/etc/samba/smb.conf.d/gonas.conf", "path to Samba config include file")
	apply := flag.Bool("apply", false, "write config files to system (requires sudo/root)")
	flag.Parse()

	if err := db.Init(*dbPath); err != nil {
		log.Fatalf("open db: %v", err)
	}
	defer db.Close()

	// Generate NFS exports
	nfsContent, err := generateNFSExports()
	if err != nil {
		log.Fatalf("generate nfs exports: %v", err)
	}

	// Generate Samba config
	smbContent, err := generateSMBConfig()
	if err != nil {
		log.Fatalf("generate smb config: %v", err)
	}

	if *apply {
		// Write NFS exports
		if err := os.MkdirAll(filepath.Dir(*nfsExport), 0o755); err != nil {
			log.Fatalf("create nfs export dir: %v", err)
		}
		if err := os.WriteFile(*nfsExport, []byte(nfsContent), 0o644); err != nil {
			log.Fatalf("write nfs export: %v", err)
		}
		fmt.Printf("Wrote NFS exports to %s\n", *nfsExport)

		// Write Samba config
		if err := os.MkdirAll(filepath.Dir(*smbConf), 0o755); err != nil {
			log.Fatalf("create smb conf dir: %v", err)
		}
		if err := os.WriteFile(*smbConf, []byte(smbContent), 0o644); err != nil {
			log.Fatalf("write smb conf: %v", err)
		}
		fmt.Printf("Wrote Samba config to %s\n", *smbConf)

		fmt.Println("\nRestart services:")
		fmt.Println("  sudo exportfs -ra         # reload NFS exports")
		fmt.Println("  sudo systemctl restart smbd nmbd  # restart Samba")
	} else {
		fmt.Println("=== NFS Exports ===")
		fmt.Println(nfsContent)
		fmt.Println("\n=== Samba Config ===")
		fmt.Println(smbContent)
		fmt.Println("\nRe-run with -apply to write to system files")
	}
}

func generateNFSExports() (string, error) {
	shares, err := db.ListNFSShares()
	if err != nil {
		return "", err
	}

	out := "# GoNAS NFS Exports (auto-generated)\n"
	for _, nfs := range shares {
		if !nfs.Enabled {
			continue
		}
		sf, err := db.GetSharedFolder(nfs.ShareID)
		if err != nil {
			log.Printf("warning: skip nfs share %d (shared folder not found): %v", nfs.ID, err)
			continue
		}
		poolPath, err := db.GetStoragePoolPath(sf.PoolID)
		if err != nil {
			log.Printf("warning: skip nfs share %d (pool not found): %v", nfs.ID, err)
			continue
		}
		fullPath := filepath.Join(poolPath, sf.RelativePath)
		out += fmt.Sprintf("%s %s(%s)\n", fullPath, nfs.ClientSpec, nfs.Options)
	}
	return out, nil
}

func generateSMBConfig() (string, error) {
	shares, err := db.ListSMBShares()
	if err != nil {
		return "", err
	}

	out := "# GoNAS Samba Shares (auto-generated)\n\n"
	for _, smb := range shares {
		if !smb.Enabled {
			continue
		}
		sf, err := db.GetSharedFolder(smb.ShareID)
		if err != nil {
			log.Printf("warning: skip smb share %d (shared folder not found): %v", smb.ID, err)
			continue
		}
		poolPath, err := db.GetStoragePoolPath(sf.PoolID)
		if err != nil {
			log.Printf("warning: skip smb share %d (pool not found): %v", smb.ID, err)
			continue
		}
		fullPath := filepath.Join(poolPath, sf.RelativePath)

		out += fmt.Sprintf("[%s]\n", smb.ShareName)
		out += fmt.Sprintf("  path = %s\n", fullPath)
		if smb.Comment != "" {
			out += fmt.Sprintf("  comment = %s\n", smb.Comment)
		}
		if smb.Browseable {
			out += "  browseable = yes\n"
		} else {
			out += "  browseable = no\n"
		}
		if smb.ReadOnly {
			out += "  read only = yes\n"
		} else {
			out += "  read only = no\n"
		}
		if smb.GuestOK {
			out += "  guest ok = yes\n"
		} else {
			out += "  guest ok = no\n"
		}
		if smb.ValidUsers != "" {
			out += fmt.Sprintf("  valid users = %s\n", smb.ValidUsers)
		}
		out += "\n"
	}
	return out, nil
}
