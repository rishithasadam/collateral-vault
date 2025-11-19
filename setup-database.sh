#!/bin/bash
# Database setup script

set -e

echo "📦 Setting up database..."

# Check if we're in the right directory
if [ ! -f "database/schema.sql" ]; then
    echo "❌ Error: database/schema.sql not found!"
    echo "Make sure you're in the collateral_vault directory"
    exit 1
fi

# Get database name
read -p "Database name (default: vault_db): " DB_NAME
DB_NAME=${DB_NAME:-vault_db}

# Get database user
read -p "Database user (default: postgres): " DB_USER
DB_USER=${DB_USER:-postgres}

echo ""
echo "Creating database: $DB_NAME"
echo "Using user: $DB_USER"
echo ""

# Create database (ignore error if exists)
psql -U "$DB_USER" -c "CREATE DATABASE $DB_NAME;" 2>/dev/null || echo "Database already exists (continuing...)"

# Run schema
echo "Running database schema..."
psql -U "$DB_USER" -d "$DB_NAME" -f database/schema.sql

echo ""
echo "✅ Database setup complete!"
echo ""
echo "Verify tables:"
psql -U "$DB_USER" -d "$DB_NAME" -c "\dt"

echo ""
echo "Database connection string for .env:"
echo "DATABASE_URL=postgresql://$DB_USER@localhost/$DB_NAME"




