#!/bin/bash
# Complete fix for build and deploy issues

set -e

echo "🔧 Fixing Anchor build and deploy..."

# Step 1: Clean everything
echo "📦 Step 1: Cleaning previous builds..."
anchor clean
rm -rf target/
rm -rf programs/*/target/

# Step 2: Verify Solana tools
echo "🔍 Step 2: Verifying Solana tools..."
if ! command -v cargo-build-sbf &> /dev/null; then
    echo "❌ cargo-build-sbf not found. Installing..."
    cargo install cargo-build-sbf
fi

if ! command -v solana &> /dev/null; then
    echo "❌ solana CLI not found. Please install Solana CLI first."
    exit 1
fi

echo "✅ Solana version: $(solana --version)"
echo "✅ cargo-build-sbf found: $(which cargo-build-sbf)"

# Step 3: Build using cargo-build-sbf directly
echo "🔨 Step 3: Building program with cargo-build-sbf..."
cd programs/collateral_vault

# Build in release mode
cargo build-sbf --release

# Check if .so file was created
if [ -f "../../target/deploy/collateral_vault.so" ]; then
    echo "✅ Build successful! Found: target/deploy/collateral_vault.so"
    ls -lh ../../target/deploy/collateral_vault.so
else
    # Try to find where it was built
    echo "🔍 Searching for built .so file..."
    find ../../target -name "*.so" -type f 2>/dev/null | head -5
    
    # If found elsewhere, copy it
    SO_FILE=$(find ../../target -name "collateral_vault.so" -type f 2>/dev/null | head -1)
    if [ -n "$SO_FILE" ]; then
        echo "📋 Found .so file at: $SO_FILE"
        mkdir -p ../../target/deploy
        cp "$SO_FILE" ../../target/deploy/collateral_vault.so
        echo "✅ Copied to target/deploy/collateral_vault.so"
    else
        echo "❌ Build failed! .so file not found anywhere."
        echo "Trying alternative build method..."
        
        # Try building with anchor build
        cd ../..
        anchor build -- --release
        
        if [ -f "target/deploy/collateral_vault.so" ]; then
            echo "✅ Build successful with anchor build!"
        else
            echo "❌ Build still failed. Checking for errors..."
            exit 1
        fi
    fi
fi

cd ../..

# Step 4: Verify IDL was generated
if [ ! -f "target/idl/collateral_vault.json" ]; then
    echo "⚠️  IDL not found. Generating..."
    anchor idl parse -f programs/collateral_vault/src/lib.rs -o target/idl/collateral_vault.json || true
fi

# Step 5: Deploy
echo ""
echo "🚀 Step 4: Deploying to devnet..."
anchor deploy --provider.cluster devnet

echo ""
echo "✅ Deployment complete!"




