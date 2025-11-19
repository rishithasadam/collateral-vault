#!/bin/bash
# Complete build script that ensures .so file is created

set -e  # Exit on error

echo "🔨 Building Collateral Vault Program..."
echo ""

# Step 1: Clean
echo "📦 Cleaning previous builds..."
anchor clean 2>/dev/null || true
rm -rf target/deploy/
rm -rf programs/*/target/

# Step 2: Create deploy directory
echo "📁 Creating deploy directory..."
mkdir -p target/deploy

# Step 3: Build with cargo-build-sbf directly
echo "🔧 Building with cargo-build-sbf..."
cd programs/collateral_vault

# Check if cargo-build-sbf exists
if ! command -v cargo-build-sbf &> /dev/null; then
    echo "❌ cargo-build-sbf not found!"
    echo "Installing cargo-build-sbf..."
    cargo install cargo-build-sbf
fi

# Build the program
echo "Building in release mode..."
cargo build-sbf -- --release

# Step 4: Find and copy the .so file
echo ""
echo "🔍 Locating built .so file..."

# The .so file is typically in one of these locations:
# - target/sbf-solana-solana/release/collateral_vault.so (from program directory)
# - ../../target/sbf-solana-solana/release/collateral_vault.so (from workspace root)

SO_FILE=""
if [ -f "target/sbf-solana-solana/release/collateral_vault.so" ]; then
    SO_FILE="target/sbf-solana-solana/release/collateral_vault.so"
    echo "✅ Found at: $SO_FILE"
elif [ -f "../../target/sbf-solana-solana/release/collateral_vault.so" ]; then
    SO_FILE="../../target/sbf-solana-solana/release/collateral_vault.so"
    echo "✅ Found at: $SO_FILE"
else
    # Search for it
    echo "🔍 Searching for .so file..."
    SO_FILE=$(find ../../target -name "collateral_vault.so" -type f 2>/dev/null | head -1)
    if [ -n "$SO_FILE" ]; then
        echo "✅ Found at: $SO_FILE"
    else
        echo "❌ ERROR: .so file not found after build!"
        echo "Build may have failed. Check for errors above."
        exit 1
    fi
fi

# Remove any existing directory or file with that name
echo "🧹 Cleaning up any existing deploy artifacts..."
rm -rf ../../target/deploy/collateral_vault.so
rm -rf ../../target/deploy/
mkdir -p ../../target/deploy

# Verify source file is actually a file (not directory)
if [ -d "$SO_FILE" ]; then
    echo "❌ ERROR: Source .so file is a directory! Build failed."
    exit 1
fi

# Copy to deploy directory
echo "📋 Copying to target/deploy/..."
cp "$SO_FILE" ../../target/deploy/collateral_vault.so

# Verify it's a file, not a directory
if [ -d "../../target/deploy/collateral_vault.so" ]; then
    echo "❌ ERROR: .so file is a directory after copy! Something is wrong."
    exit 1
fi

if [ ! -f "../../target/deploy/collateral_vault.so" ]; then
    echo "❌ ERROR: Failed to create .so file!"
    exit 1
fi

echo "✅ Success! File copied to target/deploy/collateral_vault.so"
ls -lh ../../target/deploy/collateral_vault.so
file ../../target/deploy/collateral_vault.so

cd ../..

# Step 5: Generate IDL
echo ""
echo "📄 Generating IDL..."
if [ ! -f "target/idl/collateral_vault.json" ]; then
    mkdir -p target/idl
    anchor idl parse -f programs/collateral_vault/src/lib.rs -o target/idl/collateral_vault.json || {
        echo "⚠️  IDL generation failed, but continuing..."
    }
fi

echo ""
echo "✅ Build complete!"
echo "📁 Output: target/deploy/collateral_vault.so"
echo ""
echo "To deploy, run:"
echo "  anchor deploy --provider.cluster devnet"

