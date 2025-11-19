#!/bin/bash
# Script to rebuild and deploy Anchor program

set -e  # Exit on error

echo "🔨 Step 1: Cleaning previous build..."
anchor clean

echo "🔨 Step 2: Building Anchor program..."
anchor build

echo "✅ Step 3: Verifying build output..."
if [ -f "target/deploy/collateral_vault.so" ]; then
    echo "✅ Build successful! Found: target/deploy/collateral_vault.so"
    ls -lh target/deploy/collateral_vault.so
else
    echo "❌ Build failed! .so file not found."
    echo "Checking for build errors..."
    exit 1
fi

echo ""
echo "🚀 Step 4: Deploying to devnet..."
anchor deploy --provider.cluster devnet

echo ""
echo "✅ Deployment complete!"




