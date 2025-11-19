#!/bin/bash

# Script to copy all updated backend files from Windows to Linux

set -e

echo "📋 Copying updated backend files from Windows to Linux..."
echo ""

BACKEND_DIR="$HOME/solana-projects/collateral_vault/backend"
WINDOWS_BACKEND="/mnt/c/Users/91934/OneDrive/Desktop/solana-projects/collateral_vault/backend"

if [ ! -d "$WINDOWS_BACKEND" ]; then
    echo "❌ Windows backend directory not found at: $WINDOWS_BACKEND"
    echo "   Make sure you're running this in WSL or adjust the path"
    exit 1
fi

cd "$BACKEND_DIR"

# Backup existing files
echo "💾 Backing up existing files..."
mkdir -p backups
cp src/main.rs backups/main.rs.backup.$(date +%Y%m%d_%H%M%S) 2>/dev/null || true
cp src/vault_manager.rs backups/vault_manager.rs.backup.$(date +%Y%m%d_%H%M%S) 2>/dev/null || true

# Copy updated files
echo "📁 Copying main.rs..."
if [ -f "$WINDOWS_BACKEND/src/main.rs" ]; then
    cp "$WINDOWS_BACKEND/src/main.rs" src/main.rs
    echo "✅ Copied main.rs"
else
    echo "❌ main.rs not found in Windows directory"
    exit 1
fi

echo "📁 Copying vault_manager.rs..."
if [ -f "$WINDOWS_BACKEND/src/vault_manager.rs" ]; then
    cp "$WINDOWS_BACKEND/src/vault_manager.rs" src/vault_manager.rs
    echo "✅ Copied vault_manager.rs"
else
    echo "❌ vault_manager.rs not found in Windows directory"
    exit 1
fi

# Verify files
echo ""
echo "🔍 Verifying files..."
echo ""

if grep -q "async fn lock_collateral" src/vault_manager.rs; then
    echo "✅ lock_collateral method found in vault_manager.rs"
else
    echo "❌ lock_collateral method NOT found in vault_manager.rs"
fi

if grep -q "async fn unlock_collateral" src/vault_manager.rs; then
    echo "✅ unlock_collateral method found in vault_manager.rs"
else
    echo "❌ unlock_collateral method NOT found in vault_manager.rs"
fi

if grep -q "async fn transfer_collateral" src/vault_manager.rs; then
    echo "✅ transfer_collateral method found in vault_manager.rs"
else
    echo "❌ transfer_collateral method NOT found in vault_manager.rs"
fi

if grep -q "async fn lock_collateral" src/main.rs; then
    echo "✅ lock_collateral endpoint found in main.rs"
else
    echo "❌ lock_collateral endpoint NOT found in main.rs"
fi

echo ""
echo "🔨 Rebuilding backend..."
echo ""

cargo build

if [ $? -eq 0 ]; then
    echo ""
    echo "✅ Build successful!"
    echo ""
    echo "🚀 Start backend with: cargo run"
else
    echo ""
    echo "❌ Build failed! Check errors above."
    exit 1
fi



