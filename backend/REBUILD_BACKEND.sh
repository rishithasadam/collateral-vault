#!/bin/bash

# Script to rebuild backend with lock/unlock/transfer endpoints

set -e

echo "🔨 Rebuilding Backend with Lock/Unlock/Transfer Endpoints..."
echo ""

cd ~/solana-projects/collateral_vault/backend

# Stop old backend
echo "🛑 Stopping old backend..."
pkill -f vault-backend 2>/dev/null || true
lsof -ti:3000 | xargs kill -9 2>/dev/null || true
sleep 2

# Clean build
echo "🧹 Cleaning..."
cargo clean

# Build
echo "🔧 Building backend..."
cargo build --release

# Check if build succeeded
if [ ! -f "target/release/vault-backend" ]; then
    echo "❌ Build failed! Check errors above."
    exit 1
fi

echo ""
echo "✅ Build successful!"
echo ""
echo "🚀 Starting backend..."
echo ""

# Run backend
cargo run



