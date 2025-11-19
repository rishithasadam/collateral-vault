#!/bin/bash
# Complete fix for deployment - handles keypair and .so file

set -e

echo "🔧 Fixing deployment setup..."

cd ~/solana-projects/collateral_vault

# Step 1: Find or build the .so file
echo "🔍 Finding .so file..."
SO_FILE=$(find . -name "collateral_vault.so" -type f 2>/dev/null | grep -v node_modules | head -1)

if [ -z "$SO_FILE" ]; then
    echo "📦 Building program..."
    cd programs/collateral_vault
    cargo build-sbf -- --release
    cd ../..
    SO_FILE=$(find . -name "collateral_vault.so" -type f 2>/dev/null | grep -v node_modules | head -1)
fi

if [ -z "$SO_FILE" ] || [ ! -f "$SO_FILE" ]; then
    echo "❌ ERROR: Could not find or build .so file!"
    exit 1
fi

echo "✅ Found .so file at: $SO_FILE"

# Step 2: Ensure deploy directory exists
mkdir -p target/deploy

# Step 3: Copy .so file to deploy directory
echo "📋 Copying to target/deploy/..."
rm -rf target/deploy/collateral_vault.so
cp "$SO_FILE" target/deploy/collateral_vault.so

# Step 4: Check if keypair exists, create if needed
if [ ! -f "target/deploy/collateral_vault-keypair.json" ]; then
    echo "🔑 Creating program keypair..."
    solana-keygen new --outfile target/deploy/collateral_vault-keypair.json --no-bip39-passphrase --force
    echo "✅ Keypair created"
fi

# Step 5: Get the program ID from keypair
PROGRAM_ID=$(solana-keygen pubkey target/deploy/collateral_vault-keypair.json)
echo "📝 Program ID: $PROGRAM_ID"

# Step 6: Update Anchor.toml with the program ID (optional, for future builds)
echo "💡 Note: Update your Anchor.toml with program ID: $PROGRAM_ID"

# Step 7: Deploy using Anchor (preferred method)
echo ""
echo "🚀 Deploying with Anchor..."
anchor deploy --provider.cluster devnet --program-keypair target/deploy/collateral_vault-keypair.json

echo ""
echo "✅ Deployment complete!"
echo "📝 Program ID: $PROGRAM_ID"




