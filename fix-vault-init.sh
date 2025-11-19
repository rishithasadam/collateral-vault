#!/bin/bash
# Fix vault initialization issue

echo "🔧 Fixing vault initialization..."

cd ~/solana-projects/collateral_vault/backend || exit 1

echo "📋 Steps to fix:"
echo ""
echo "1. The backend code has been updated to properly derive vault_ata_pubkey"
echo "2. You need to rebuild the backend:"
echo "   cd ~/solana-projects/collateral_vault/backend"
echo "   cargo build"
echo ""
echo "3. Restart the backend:"
echo "   cargo run"
echo ""
echo "4. Then try initializing the vault again:"
echo "   curl -X POST http://localhost:3000/vault/initialize \\"
echo "     -H \"Content-Type: application/json\" \\"
echo "     -d '{\"owner_pubkey\": \"3c9JegWCCS5hfVrWEMGuvbqkQHrLRWf9Dyahg8rf4y57\"}'"
echo ""



