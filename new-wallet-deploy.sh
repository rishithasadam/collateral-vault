#!/bin/bash
# Create new wallet and deploy

set -e

cd ~/solana-projects/collateral_vault

echo "🔑 Creating new wallet for deployment..."

# Create new wallet in project directory
NEW_WALLET="./deploy-wallet.json"
solana-keygen new --outfile "$NEW_WALLET" --no-bip39-passphrase --force

echo "✅ New wallet created: $NEW_WALLET"

# Get new wallet address
NEW_ADDR=$(solana address --keypair "$NEW_WALLET" --url devnet)
echo "New wallet address: $NEW_ADDR"

# Get old wallet address
OLD_ADDR=$(solana address --url devnet)
echo "Old wallet address: $OLD_ADDR"

# Transfer SOL from old to new wallet
echo ""
echo "💰 Transferring SOL to new wallet..."
solana transfer "$NEW_ADDR" 3 --url devnet --allow-unfunded-recipient

echo "⏳ Waiting for confirmation..."
sleep 5

# Check new wallet balance
echo ""
echo "💰 New wallet balance:"
solana balance --keypair "$NEW_WALLET" --url devnet

# Deploy with new wallet
echo ""
echo "🚀 Deploying with new wallet..."
anchor deploy --provider.cluster devnet --provider.wallet "$NEW_WALLET"

echo ""
echo "✅ DONE!"




