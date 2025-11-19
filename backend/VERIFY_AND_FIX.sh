#!/bin/bash

# Comprehensive script to verify and fix backend setup

set -e

echo "🔍 Verifying Backend Setup..."
echo ""

BACKEND_DIR="$HOME/solana-projects/collateral_vault/backend"
cd "$BACKEND_DIR"

# Step 1: Check if files have the methods
echo "📋 Step 1: Checking source files..."
echo ""

VAULT_MANAGER_OK=true
MAIN_RS_OK=true

if grep -q "pub async fn lock_collateral" src/vault_manager.rs; then
    echo "✅ vault_manager.rs has lock_collateral"
else
    echo "❌ vault_manager.rs MISSING lock_collateral"
    VAULT_MANAGER_OK=false
fi

if grep -q "pub async fn unlock_collateral" src/vault_manager.rs; then
    echo "✅ vault_manager.rs has unlock_collateral"
else
    echo "❌ vault_manager.rs MISSING unlock_collateral"
    VAULT_MANAGER_OK=false
fi

if grep -q "pub async fn transfer_collateral" src/vault_manager.rs; then
    echo "✅ vault_manager.rs has transfer_collateral"
else
    echo "❌ vault_manager.rs MISSING transfer_collateral"
    VAULT_MANAGER_OK=false
fi

if grep -q "async fn lock_collateral" src/main.rs; then
    echo "✅ main.rs has lock_collateral endpoint"
else
    echo "❌ main.rs MISSING lock_collateral endpoint"
    MAIN_RS_OK=false
fi

if grep -q '"/vault/lock"' src/main.rs; then
    echo "✅ main.rs has /vault/lock route"
else
    echo "❌ main.rs MISSING /vault/lock route"
    MAIN_RS_OK=false
fi

echo ""

# Step 2: Copy files if needed
if [ "$VAULT_MANAGER_OK" = false ] || [ "$MAIN_RS_OK" = false ]; then
    echo "⚠️  Files are outdated. Copying from Windows..."
    echo ""
    
    WINDOWS_BACKEND="/mnt/c/Users/91934/OneDrive/Desktop/solana-projects/collateral_vault/backend"
    
    if [ -d "$WINDOWS_BACKEND" ]; then
        # Backup
        mkdir -p backups
        cp src/main.rs backups/main.rs.backup.$(date +%Y%m%d_%H%M%S) 2>/dev/null || true
        cp src/vault_manager.rs backups/vault_manager.rs.backup.$(date +%Y%m%d_%H%M%S) 2>/dev/null || true
        
        # Copy
        if [ "$MAIN_RS_OK" = false ]; then
            echo "📁 Copying main.rs..."
            cp "$WINDOWS_BACKEND/src/main.rs" src/main.rs
        fi
        
        if [ "$VAULT_MANAGER_OK" = false ]; then
            echo "📁 Copying vault_manager.rs..."
            cp "$WINDOWS_BACKEND/src/vault_manager.rs" src/vault_manager.rs
        fi
        
        echo "✅ Files copied"
        echo ""
    else
        echo "❌ Windows backend directory not found!"
        echo "   Expected: $WINDOWS_BACKEND"
        echo "   Please copy files manually or adjust the path"
        exit 1
    fi
else
    echo "✅ All source files are up to date"
    echo ""
fi

# Step 3: Stop old backend
echo "🛑 Step 2: Stopping old backend..."
pkill -f vault-backend 2>/dev/null || true
lsof -ti:3000 | xargs kill -9 2>/dev/null || true
sleep 2
echo "✅ Old backend stopped"
echo ""

# Step 4: Clean and rebuild
echo "🔨 Step 3: Rebuilding backend..."
cargo clean
cargo build

if [ $? -ne 0 ]; then
    echo ""
    echo "❌ Build failed! Check errors above"
    exit 1
fi

echo ""
echo "✅ Build successful!"
echo ""

# Step 5: Verify binary
if [ -f "target/debug/vault-backend" ] || [ -f "target/release/vault-backend" ]; then
    echo "✅ Binary exists"
else
    echo "❌ Binary not found after build!"
    exit 1
fi

echo ""
echo "🚀 Step 4: Starting backend..."
echo ""
echo "=========================================="
echo "Backend should now show all endpoints:"
echo "  POST   /vault/lock"
echo "  POST   /vault/unlock"
echo "  POST   /vault/transfer"
echo "=========================================="
echo ""

# Start backend
cargo run



