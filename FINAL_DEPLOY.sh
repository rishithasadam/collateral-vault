#!/bin/bash
# Final working deploy script

set -e

cd ~/solana-projects/collateral_vault

echo "🔨 Building program..."
cd programs/collateral_vault

# Try building without --release first
cargo build-sbf 2>&1 | tee /tmp/build.log

# If that fails, try with release
if [ $? -ne 0 ]; then
    echo "Trying with release flag..."
    cargo build-sbf --release
fi

cd ../..

echo "🔍 Finding .so file..."
# Search in all possible locations
SO_FILE=""

# Check common locations
if [ -f "target/sbf-solana-solana/release/collateral_vault.so" ]; then
    SO_FILE="target/sbf-solana-solana/release/collateral_vault.so"
elif [ -f "target/sbf-solana-solana/debug/collateral_vault.so" ]; then
    SO_FILE="target/sbf-solana-solana/debug/collateral_vault.so"
elif [ -f "programs/collateral_vault/target/sbf-solana-solana/release/collateral_vault.so" ]; then
    SO_FILE="programs/collateral_vault/target/sbf-solana-solana/release/collateral_vault.so"
elif [ -f "programs/collateral_vault/target/sbf-solana-solana/debug/collateral_vault.so" ]; then
    SO_FILE="programs/collateral_vault/target/sbf-solana-solana/debug/collateral_vault.so"
else
    # Search everywhere
    SO_FILE=$(find . -name "collateral_vault.so" -type f 2>/dev/null | grep -v node_modules | head -1)
fi

if [ -z "$SO_FILE" ] || [ ! -f "$SO_FILE" ]; then
    echo "❌ ERROR: .so file not found!"
    echo "Searching for any .so files..."
    find . -name "*.so" -type f 2>/dev/null | head -5
    exit 1
fi

echo "✅ Found: $SO_FILE"
ls -lh "$SO_FILE"

echo "📋 Copying to deploy directory..."
mkdir -p target/deploy
rm -rf target/deploy/collateral_vault.so
cp "$SO_FILE" target/deploy/collateral_vault.so

if [ ! -f "target/deploy/collateral_vault.so" ]; then
    echo "❌ ERROR: Failed to copy!"
    exit 1
fi

echo "✅ Ready to deploy!"
ls -lh target/deploy/collateral_vault.so

echo ""
echo "🚀 Deploying..."
anchor deploy --provider.cluster devnet

echo ""
echo "✅ DONE!"




