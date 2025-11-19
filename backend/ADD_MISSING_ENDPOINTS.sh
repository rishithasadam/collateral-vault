#!/bin/bash

# Script to add missing lock/unlock/transfer endpoints to backend
# Run this on Linux if you can't copy the file from Windows

set -e

echo "🔧 Adding missing endpoints to backend..."
echo ""

BACKEND_DIR="$HOME/solana-projects/collateral_vault/backend"
MAIN_RS="$BACKEND_DIR/src/main.rs"

if [ ! -f "$MAIN_RS" ]; then
    echo "❌ Error: $MAIN_RS not found"
    exit 1
fi

# Check if endpoints already exist
if grep -q 'async fn lock_collateral' "$MAIN_RS"; then
    echo "✅ Lock endpoint already exists"
    echo "✅ Backend code is up to date!"
    echo ""
    echo "Just need to rebuild:"
    echo "  cd $BACKEND_DIR"
    echo "  cargo build"
    echo "  cargo run"
    exit 0
fi

echo "⚠️  Missing endpoints detected!"
echo ""
echo "The backend source code on Linux is outdated."
echo ""
echo "To fix this, you need to copy the updated main.rs from Windows:"
echo ""
echo "  cp /mnt/c/Users/91934/OneDrive/Desktop/solana-projects/collateral_vault/backend/src/main.rs $MAIN_RS"
echo ""
echo "Or manually add the missing code. See UPDATE_MAIN_RS_LINUX.md for details."
echo ""
echo "After updating the file, run:"
echo "  cd $BACKEND_DIR"
echo "  cargo build"
echo "  cargo run"



