#!/bin/bash

# Quick fix for transfer database error

set -e

echo "🔧 Fixing Transfer Database Error..."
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

# Step 2: Verify the fix is in the file
echo ""
echo "🔍 Step 2: Verifying fix..."
if grep -q "to_vault_ata_pda.to_string()" src/vault_manager.rs; then
    echo "✅ Fix found in file"
else
    echo "❌ Fix not found! File might not be updated correctly"
    exit 1
fi

# Step 3: Clean database
echo ""
echo "🗄️  Step 3: Cleaning database..."
echo "   Removing rows with empty vault_ata_pubkey..."

psql vault_db << 'EOF'
-- Check for bad entries
SELECT COUNT(*) as bad_entries FROM vaults WHERE vault_ata_pubkey = '' OR vault_ata_pubkey IS NULL;

-- Delete bad entries (only if they exist)
DELETE FROM vaults WHERE vault_ata_pubkey = '' OR vault_ata_pubkey IS NULL;

-- Show remaining count
SELECT COUNT(*) as remaining FROM vaults;
EOF

echo "✅ Database cleaned"

# Step 4: Stop old backend
echo ""
echo "🛑 Step 4: Stopping old backend..."
pkill -f vault-backend 2>/dev/null || true
lsof -ti:3000 | xargs kill -9 2>/dev/null || true
sleep 2
echo "✅ Backend stopped"

# Step 5: Rebuild
echo ""
echo "🔨 Step 5: Rebuilding backend..."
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
echo "🚀 Step 6: Starting backend..."
echo ""
echo "=========================================="
echo "Backend is ready! Transfer should work now."
echo "=========================================="
echo ""

cargo run



