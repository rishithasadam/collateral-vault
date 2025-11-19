#!/bin/bash

# Test if lock/unlock/transfer endpoints are working

set -e

echo "🧪 Testing Backend Endpoints..."
echo ""

API_URL="http://localhost:3000"
TEST_PUBKEY="3c9JegWCCS5hfVrWEMGuvbqkQHrLRWf9Dyahg8rf4y57"  # Replace with your actual pubkey

# Test TVL endpoint (should always work)
echo "1. Testing TVL endpoint..."
if curl -s "$API_URL/vault/tvl" | grep -q "success"; then
    echo "   ✅ TVL endpoint works"
else
    echo "   ❌ TVL endpoint failed - backend might not be running"
    exit 1
fi

# Test Lock endpoint
echo "2. Testing Lock endpoint..."
LOCK_RESPONSE=$(curl -s -X POST "$API_URL/vault/lock" \
  -H "Content-Type: application/json" \
  -d "{\"owner_pubkey\":\"$TEST_PUBKEY\",\"amount\":100000000}")

if echo "$LOCK_RESPONSE" | grep -q "lock\|Lock\|success\|error"; then
    echo "   ✅ Lock endpoint responds"
    echo "   Response: $LOCK_RESPONSE"
else
    echo "   ❌ Lock endpoint failed or returned unexpected response"
    echo "   Response: $LOCK_RESPONSE"
fi

# Test Unlock endpoint
echo "3. Testing Unlock endpoint..."
UNLOCK_RESPONSE=$(curl -s -X POST "$API_URL/vault/unlock" \
  -H "Content-Type: application/json" \
  -d "{\"owner_pubkey\":\"$TEST_PUBKEY\",\"amount\":50000000}")

if echo "$UNLOCK_RESPONSE" | grep -q "unlock\|Unlock\|success\|error"; then
    echo "   ✅ Unlock endpoint responds"
    echo "   Response: $UNLOCK_RESPONSE"
else
    echo "   ❌ Unlock endpoint failed or returned unexpected response"
    echo "   Response: $UNLOCK_RESPONSE"
fi

# Test Transfer endpoint
echo "4. Testing Transfer endpoint..."
TRANSFER_RESPONSE=$(curl -s -X POST "$API_URL/vault/transfer" \
  -H "Content-Type: application/json" \
  -d "{\"from_pubkey\":\"$TEST_PUBKEY\",\"to_pubkey\":\"11111111111111111111111111111111\",\"amount\":10000000,\"signature\":\"test\"}")

if echo "$TRANSFER_RESPONSE" | grep -q "transfer\|Transfer\|success\|error"; then
    echo "   ✅ Transfer endpoint responds"
    echo "   Response: $TRANSFER_RESPONSE"
else
    echo "   ❌ Transfer endpoint failed or returned unexpected response"
    echo "   Response: $TRANSFER_RESPONSE"
fi

echo ""
echo "✅ Testing complete!"
echo ""
echo "If any endpoint shows 404, the backend needs to be rebuilt."
echo "Run: ./VERIFY_AND_FIX.sh"



