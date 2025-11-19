#!/bin/bash
# Restart backend properly

echo "🔄 Restarting backend..."

# 1. Kill old backend process
echo "1. Stopping old backend..."
pkill -f vault-backend || true
lsof -ti:3000 | xargs kill -9 2>/dev/null || true
sleep 2

# 2. Verify port is free
if lsof -ti:3000 > /dev/null 2>&1; then
  echo "⚠️  Port 3000 still in use, trying harder..."
  fuser -k 3000/tcp 2>/dev/null || true
  sleep 1
fi

# 3. Rebuild
echo "2. Rebuilding backend..."
cd ~/solana-projects/collateral_vault/backend
cargo build

# 4. Start new backend
echo "3. Starting backend..."
echo ""
cargo run



