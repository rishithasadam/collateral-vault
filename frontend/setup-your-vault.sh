#!/bin/bash
# Setup vault for your wallet

WALLET_ADDRESS="3c9JegWCCS5hfVrWEMGuvbqkQHrLRWf9Dyahg8rf4y57"
API_URL="http://localhost:3000"

echo "🔍 Checking vault for wallet: $WALLET_ADDRESS"
echo ""

# Check if vault exists
echo "1. Checking vault status..."
RESPONSE=$(curl -s "$API_URL/vault/balance/$WALLET_ADDRESS")
echo "$RESPONSE" | python3 -m json.tool 2>/dev/null || echo "$RESPONSE"
echo ""

# Check if vault exists
if echo "$RESPONSE" | grep -q '"success":true'; then
  echo "✅ Vault already exists!"
  echo ""
  echo "📊 Vault Details:"
  echo "$RESPONSE" | python3 -m json.tool 2>/dev/null || echo "$RESPONSE"
else
  echo "⚠️  Vault not found. Initializing..."
  echo ""
  
  # Initialize vault
  echo "2. Initializing vault..."
  INIT_RESPONSE=$(curl -s -X POST "$API_URL/vault/initialize" \
    -H "Content-Type: application/json" \
    -d "{\"owner_pubkey\": \"$WALLET_ADDRESS\"}")
  
  echo "$INIT_RESPONSE" | python3 -m json.tool 2>/dev/null || echo "$INIT_RESPONSE"
  echo ""
  
  if echo "$INIT_RESPONSE" | grep -q '"success":true'; then
    echo "✅ Vault initialized successfully!"
    echo ""
    echo "3. Fetching vault details..."
    sleep 1
    curl -s "$API_URL/vault/balance/$WALLET_ADDRESS" | python3 -m json.tool 2>/dev/null || \
      curl -s "$API_URL/vault/balance/$WALLET_ADDRESS"
  else
    echo "❌ Failed to initialize vault"
    echo "Response: $INIT_RESPONSE"
  fi
fi

echo ""
echo "📋 Next steps:"
echo "   1. Refresh your app at http://localhost:5174"
echo "   2. Your vault balance should now appear"
echo "   3. You can test deposits/withdrawals"
echo ""



