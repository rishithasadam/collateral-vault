#!/bin/bash
# Fix the deploy directory issue

set -e

echo "🔧 Fixing deploy directory issue..."

cd ~/solana-projects/collateral_vault

# Step 1: Remove the incorrect directory/file
echo "🧹 Cleaning up target/deploy..."
rm -rf target/deploy/collateral_vault.so
rm -rf target/deploy/

# Step 2: Recreate deploy directory
echo "📁 Creating fresh deploy directory..."
mkdir -p target/deploy

# Step 3: Build the program properly
echo "🔨 Building program..."
cd programs/collateral_vault

# Build with cargo-build-sbf
cargo build-sbf --release

# Step 4: Find the actual .so file
echo "🔍 Finding built .so file..."
SO_FILE=""

# Check common locations
if [ -f "target/sbf-solana-solana/release/collateral_vault.so" ]; then
    SO_FILE="target/sbf-solana-solana/release/collateral_vault.so"
elif [ -f "../../target/sbf-solana-solana/release/collateral_vault.so" ]; then
    SO_FILE="../../target/sbf-solana-solana/release/collateral_vault.so"
else
    # Search for it
    SO_FILE=$(find ../../target -name "collateral_vault.so" -type f 2>/dev/null | head -1)
fi

if [ -z "$SO_FILE" ] || [ ! -f "$SO_FILE" ]; then
    echo "❌ ERROR: Could not find .so file after build!"
    echo "Build may have failed. Please check for errors above."
    exit 1
fi

echo "✅ Found .so file at: $SO_FILE"

# Step 5: Verify it's actually a file (not a directory)
if [ -d "$SO_FILE" ]; then
    echo "❌ ERROR: $SO_FILE is a directory, not a file!"
    echo "Removing it..."
    rm -rf "$SO_FILE"
    echo "Please rebuild the program."
    exit 1
fi

# Step 6: Copy to deploy directory
echo "📋 Copying to target/deploy/..."
mkdir -p ../../target/deploy
cp "$SO_FILE" ../../target/deploy/collateral_vault.so

# Step 7: Verify it's a file
if [ ! -f "../../target/deploy/collateral_vault.so" ]; then
    echo "❌ ERROR: Failed to create .so file in deploy directory!"
    exit 1
fi

if [ -d "../../target/deploy/collateral_vault.so" ]; then
    echo "❌ ERROR: .so is still a directory! Something is very wrong."
    exit 1
fi

# Verify file properties
echo "✅ Verifying file..."
ls -lh ../../target/deploy/collateral_vault.so
file ../../target/deploy/collateral_vault.so

cd ../..

echo ""
echo "✅ Fix complete! The .so file is now properly created."
echo ""
echo "You can now deploy with:"
echo "  anchor deploy --provider.cluster devnet"




