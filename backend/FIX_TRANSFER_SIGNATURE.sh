#!/bin/bash

# Fix transfer signature duplicate issue

set -e

echo "🔧 Fixing Transfer Signature Issue..."
echo ""

BACKEND_DIR="$HOME/solana-projects/collateral_vault/backend"
cd "$BACKEND_DIR"

# Step 1: Copy updated vault_manager.rs
echo "📁 Step 1: Copying updated vault_manager.rs..."
WINDOWS_BACKEND="/mnt/c/Users/91934/OneDrive/Desktop/solana-projects/collateral_vault/backend"

if [ -f "$WINDOWS_BACKEND/src/vault_manager.rs" ]; then
    cp "$WINDOWS_BACKEND/src/vault_manager.rs" src/vault_manager.rs
    echo "✅ File copied"
else
    echo "❌ File not found. Please copy manually:"
    echo "   cp /mnt/c/Users/91934/OneDrive/Desktop/solana-projects/collateral_vault/backend/src/vault_manager.rs src/vault_manager.rs"
    exit 1
fi

# Step 2: Verify the fix
echo ""
echo "🔍 Step 2: Verifying fix..."
if grep -q "sender_signature = format!" src/vault_manager.rs; then
    echo "✅ Fix found in file"
else
    echo "❌ Fix not found! File might not be updated correctly"
    exit 1
fi

# Step 3: Stop old backend
echo ""
echo "🛑 Step 3: Stopping old backend..."
pkill -f vault-backend 2>/dev/null || true
lsof -ti:3000 | xargs kill -9 2>/dev/null || true
sleep 2
echo "✅ Backend stopped"

# Step 4: Rebuild
echo ""
echo "🔨 Step 4: Rebuilding backend..."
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
echo "🚀 Step 5: Starting backend..."
echo ""
echo "=========================================="
echo "Transfer should work now!"
echo "Each transaction will have a unique signature."
echo "=========================================="
echo ""

cargo run



