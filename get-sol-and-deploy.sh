#!/bin/bash
# Get devnet SOL and deploy

set -e

cd ~/solana-projects/collateral_vault

echo "💰 Checking SOL balance..."
BALANCE=$(solana balance --url devnet 2>/dev/null | grep -oP '\d+\.\d+' | head -1 || echo "0")

echo "Current balance: $BALANCE SOL"

# Check if we need more SOL (need at least 3 SOL for deployment)
if (( $(echo "$BALANCE < 3" | bc -l) )); then
    echo "💸 Requesting airdrop of 2 SOL..."
    solana airdrop 2 --url devnet
    
    echo "⏳ Waiting for confirmation..."
    sleep 5
    
    echo "💰 New balance:"
    solana balance --url devnet
fi

echo ""
echo "🚀 Deploying..."
anchor deploy --provider.cluster devnet

echo ""
echo "✅ DONE!"




