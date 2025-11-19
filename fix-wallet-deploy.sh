#!/bin/bash
# Fix wallet and deploy

set -e

cd ~/solana-projects/collateral_vault

echo "🔍 Checking wallet configuration..."

# Check current wallet
WALLET_PATH="$HOME/.config/solana/id.json"
echo "Wallet path: $WALLET_PATH"

# Verify wallet exists and is valid
if [ ! -f "$WALLET_PATH" ]; then
    echo "❌ Wallet not found at $WALLET_PATH"
    echo "Creating new wallet..."
    solana-keygen new --outfile "$WALLET_PATH" --no-bip39-passphrase --force
fi

# Get wallet address
WALLET_ADDR=$(solana address --url devnet)
echo "Wallet address: $WALLET_ADDR"

# Check balance
BALANCE=$(solana balance --url devnet | grep -oP '\d+\.\d+' | head -1)
echo "Balance: $BALANCE SOL"

# Set the wallet explicitly
export SOLANA_WALLET="$WALLET_PATH"

# Try deploying with explicit wallet
echo ""
echo "🚀 Deploying with explicit wallet..."
anchor deploy --provider.cluster devnet --provider.wallet "$WALLET_PATH"

echo ""
echo "✅ DONE!"




