#!/bin/bash
# Complete build and deploy script - runs everything

set -e

cd ~/solana-projects/collateral_vault

echo "🔨 Step 1: Building program..."
cd programs/collateral_vault
cargo build-sbf -- --release
cd ../..

echo "🔍 Step 2: Finding .so file..."
SO_FILE=$(find . -name "collateral_vault.so" -type f 2>/dev/null | grep -v node_modules | head -1)

if [ -z "$SO_FILE" ] || [ ! -f "$SO_FILE" ]; then
    echo "❌ ERROR: .so file not found after build!"
    echo "Checking build output..."
    find . -name "*.so" -type f 2>/dev/null
    exit 1
fi

echo "✅ Found: $SO_FILE"

echo "📋 Step 3: Copying to deploy directory..."
mkdir -p target/deploy
rm -rf target/deploy/collateral_vault.so
cp "$SO_FILE" target/deploy/collateral_vault.so

if [ ! -f "target/deploy/collateral_vault.so" ]; then
    echo "❌ ERROR: Failed to copy file!"
    exit 1
fi

echo "✅ File ready: target/deploy/collateral_vault.so"
ls -lh target/deploy/collateral_vault.so

echo ""
echo "🚀 Step 4: Deploying to devnet..."
anchor deploy --provider.cluster devnet

echo ""
echo "✅ DONE!"




