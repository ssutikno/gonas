package main

import (
	"flag"
	"fmt"
	"log"
	"os"

	"gonas/internal/db"
)

func main() {
	dbPath := flag.String("db", "data/gonas.db", "path to sqlite db file")
	migration := flag.String("migration", "migrations/001_init.sql", "path to migration SQL file")
	username := flag.String("user", "", "admin username to create")
	password := flag.String("pass", "", "admin password")
	flag.Parse()

	if err := os.MkdirAll("data", 0o755); err != nil {
		log.Fatalf("create data dir: %v", err)
	}

	// Initialize database
	if err := db.Init(*dbPath); err != nil {
		log.Fatalf("init db: %v", err)
	}
	defer db.Close()

	// Run migration
	sqlBytes, err := os.ReadFile(*migration)
	if err != nil {
		log.Fatalf("read migration: %v", err)
	}

	if _, err := db.Conn.Exec(string(sqlBytes)); err != nil {
		log.Fatalf("exec migration: %v", err)
	}

	fmt.Printf("Initialized database at %s\n", *dbPath)

	// Create admin user if provided
	if *username != "" && *password != "" {
		id, err := db.CreateUser(*username, *password, true)
		if err != nil {
			log.Printf("Warning: Failed to create admin user: %v", err)
		} else {
			fmt.Printf("Created admin user '%s' with ID %d\n", *username, id)
		}
	}
}
