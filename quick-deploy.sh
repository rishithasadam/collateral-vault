#!/bin/bash
# Quick deploy script that finds and deploys the .so file

set -e

echo "🔍 Finding .so file..."

# Search for the .so file
SO_FILE=$(find . -name "collateral_vault.so" -type f 2>/dev/null | grep -v node_modules | head -1)

if [ -z "$SO_FILE" ]; then
    echo "❌ .so file not found! Building first..."
    
    # Build it
    cd programs/collateral_vault
    cargo build-sbf -- --release
    cd ../..
    
    # Search again
    SO_FILE=$(find . -name "collateral_vault.so" -type f 2>/dev/null | grep -v node_modules | head -1)
fi

if [ -z "$SO_FILE" ] || [ ! -f "$SO_FILE" ]; then
    echo "❌ ERROR: Could not find or build .so file!"
    exit 1
fi

echo "✅ Found .so file at: $SO_FILE"

# Ensure deploy directory exists
mkdir -p target/deploy

# Remove any existing file/directory
rm -rf target/deploy/collateral_vault.so

# Copy to deploy directory
cp "$SO_FILE" target/deploy/collateral_vault.so

# Verify
if [ ! -f "target/deploy/collateral_vault.so" ]; then
    echo "❌ ERROR: Failed to copy file!"
    exit 1
fi

echo "✅ File ready at: target/deploy/collateral_vault.so"
ls -lh target/deploy/collateral_vault.so

# Deploy
echo ""
echo "🚀 Deploying to devnet..."
anchor deploy --provider.cluster devnet

echo ""
echo "✅ Deployment complete!"




