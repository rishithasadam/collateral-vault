#!/bin/bash
# Quick fix script for Anchor build-bpf error

echo "Fixing Solana platform tools..."

# Update Solana CLI to latest stable
echo "Step 1: Updating Solana CLI..."
sh -c "$(curl -sSfL https://release.solana.com/stable/install)"

# Add to PATH
export PATH="$HOME/.local/share/solana/install/active_release/bin:$PATH"

# Initialize platform tools
echo "Step 2: Installing platform tools..."
solana-install init 1.18.26

# Verify installation
echo "Step 3: Verifying installation..."
solana --version
which cargo-build-sbf

# Try building
echo "Step 4: Building Anchor program..."
anchor clean
anchor build

echo "Done! If build succeeded, add this to your ~/.bashrc or ~/.zshrc:"
echo 'export PATH="$HOME/.local/share/solana/install/active_release/bin:$PATH"'




