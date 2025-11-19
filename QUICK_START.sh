#!/bin/bash
# Quick start script for the collateral vault system

set -e

echo "🚀 Starting Collateral Vault System..."
echo ""

# Colors for output
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Step 1: Check prerequisites
echo "📋 Step 1: Checking prerequisites..."

if ! command -v psql &> /dev/null; then
    echo "❌ PostgreSQL not found. Please install PostgreSQL."
    exit 1
fi

if ! command -v cargo &> /dev/null; then
    echo "❌ Rust/Cargo not found. Please install Rust."
    exit 1
fi

if ! command -v npm &> /dev/null; then
    echo "❌ npm not found. Please install Node.js."
    exit 1
fi

echo "✅ Prerequisites check passed"
echo ""

# Step 2: Database setup
echo "📦 Step 2: Setting up database..."

read -p "Database name (default: vault_db): " DB_NAME
DB_NAME=${DB_NAME:-vault_db}

read -p "Database user (default: postgres): " DB_USER
DB_USER=${DB_USER:-postgres}

# Create database if it doesn't exist
psql -U "$DB_USER" -c "CREATE DATABASE $DB_NAME;" 2>/dev/null || echo "Database already exists"

# Run schema
echo "Running database schema..."
psql -U "$DB_USER" -d "$DB_NAME" -f database/schema.sql

echo "✅ Database setup complete"
echo ""

# Step 3: Backend setup
echo "🔧 Step 3: Setting up backend..."

cd backend

# Create .env if it doesn't exist
if [ ! -f .env ]; then
    echo "Creating backend .env file..."
    cat > .env << EOF
DATABASE_URL=postgresql://$DB_USER@localhost/$DB_NAME
RPC_URL=https://api.devnet.solana.com
PROGRAM_ID=DyrTSLcBo1UkUo62ahHva8z5WrYiBxVY51SqHf13L7hV
USDT_MINT=EPjFWdd5AufqSSqeM2qN1xzybapC8G4wEGGkZwyTDt1v
EOF
    echo "✅ Created backend .env"
else
    echo "⚠️  Backend .env already exists"
fi

# Build backend
echo "Building backend..."
cargo build --release

echo "✅ Backend setup complete"
echo ""

# Step 4: Frontend setup
echo "🎨 Step 4: Setting up frontend..."

cd ../frontend

# Create .env if it doesn't exist
if [ ! -f .env ]; then
    echo "Creating frontend .env file..."
    cat > .env << EOF
VITE_RPC_URL=https://api.devnet.solana.com
VITE_PROGRAM_ID=DyrTSLcBo1UkUo62ahHva8z5WrYiBxVY51SqHf13L7hV
VITE_USDT_MINT=EPjFWdd5AufqSSqeM2qN1xzybapC8G4wEGGkZwyTDt1v
VITE_API_URL=http://localhost:3000
EOF
    echo "✅ Created frontend .env"
else
    echo "⚠️  Frontend .env already exists"
fi

# Install dependencies
if [ ! -d "node_modules" ]; then
    echo "Installing frontend dependencies..."
    npm install
    echo "✅ Dependencies installed"
else
    echo "⚠️  Dependencies already installed"
fi

echo "✅ Frontend setup complete"
echo ""

# Step 5: Summary
cd ..

echo ""
echo "${GREEN}✅ Setup Complete!${NC}"
echo ""
echo "Next steps:"
echo ""
echo "1. ${YELLOW}Start the backend:${NC}"
echo "   cd backend && cargo run"
echo ""
echo "2. ${YELLOW}Start the frontend (in another terminal):${NC}"
echo "   cd frontend && npm run dev"
echo ""
echo "3. ${YELLOW}Initialize vault authority:${NC}"
echo "   npx ts-node scripts/initialize-vault-authority.ts"
echo ""
echo "4. ${YELLOW}Open frontend in browser and connect wallet${NC}"
echo ""
echo "See NEXT_STEPS.md for detailed instructions."
echo ""




