package main

import (
	"context"
	"fmt"
	"os"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5/pgxpool"
)

func getEnv(key, defaultValue string) string {
	if value := os.Getenv(key); value != "" {
		return value
	}
	return defaultValue
}

func main() {
	// Venue DB - use environment variables or defaults
	venueHost := getEnv("VENUE_DB_HOST", "postgres-venue")
	venueUser := getEnv("VENUE_DB_USER", "venue_user")
	venuePass := getEnv("VENUE_DB_PASSWORD", "venue_pass")
	venuePort := getEnv("VENUE_DB_PORT", "5432")
	venueDB := getEnv("VENUE_DB_NAME", "venue")
	
	venueDSN := fmt.Sprintf("postgres://%s:%s@%s:%s/%s?sslmode=disable",
		venueUser, venuePass, venueHost, venuePort, venueDB)
	venuePool, err := pgxpool.New(context.Background(), venueDSN)
	if err != nil {
		panic(fmt.Sprintf("failed to connect to venue DB: %v", err))
	}
	defer venuePool.Close()

	fmt.Println("🌱 Seeding sample data...")

	// Create sample venue
	venueID := uuid.New().String()
	_, err = venuePool.Exec(context.Background(),
		`INSERT INTO venues (id, name, timezone, address) VALUES ($1, $2, $3, $4) ON CONFLICT (id) DO NOTHING`,
		venueID, "Test Restaurant", "Europe/Moscow", "123 Main St")
	if err != nil {
		fmt.Printf("⚠️  Warning: Failed to insert venue (might already exist): %v\n", err)
	} else {
		fmt.Printf("✅ Created venue: %s (Test Restaurant)\n", venueID)
	}

	// Create sample room
	roomID := uuid.New().String()
	_, err = venuePool.Exec(context.Background(),
		`INSERT INTO rooms (id, venue_id, name) VALUES ($1, $2, $3) ON CONFLICT (id) DO NOTHING`,
		roomID, venueID, "Main Hall")
	if err != nil {
		fmt.Printf("⚠️  Warning: Failed to insert room (might already exist): %v\n", err)
	} else {
		fmt.Printf("✅ Created room: %s (Main Hall)\n", roomID)
	}

	// Create sample tables
	for i := 1; i <= 5; i++ {
		tableID := uuid.New().String()
		_, err = venuePool.Exec(context.Background(),
			`INSERT INTO tables (id, room_id, name, capacity, can_merge, zone) VALUES ($1, $2, $3, $4, $5, $6) ON CONFLICT (id) DO NOTHING`,
			tableID, roomID, fmt.Sprintf("Table %d", i), 4, false, "main")
		if err != nil {
			fmt.Printf("⚠️  Warning: Failed to insert table %d (might already exist): %v\n", i, err)
		} else {
			fmt.Printf("✅ Created table: %s (Table %d)\n", tableID, i)
		}
	}

	fmt.Println("✅ Sample data seeded successfully!")
}

