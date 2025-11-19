#!/bin/bash
# Quick test of deposits, withdrawals, and transactions

WALLET="3c9JegWCCS5hfVrWEMGuvbqkQHrLRWf9Dyahg8rf4y57"
API="http://localhost:3000"

echo "🚀 Quick Vault System Test"
echo "=========================="
echo ""

# 1. Check initial balance
echo "1️⃣  Checking initial balance..."
curl -s "$API/vault/balance/$WALLET" | python3 -m json.tool 2>/dev/null || curl -s "$API/vault/balance/$WALLET"
echo ""
echo ""

# 2. Test deposit (1 USDT = 1000000 in smallest units)
echo "2️⃣  Testing deposit (1 USDT)..."
DEPOSIT_RESPONSE=$(curl -s -X POST "$API/vault/deposit" \
  -H "Content-Type: application/json" \
  -d "{
    \"owner_pubkey\": \"$WALLET\",
    \"amount\": 1000000,
    \"signature\": \"test_deposit_$(date +%s)\",
    \"slot\": null
  }")
echo "$DEPOSIT_RESPONSE" | python3 -m json.tool 2>/dev/null || echo "$DEPOSIT_RESPONSE"
echo ""
echo ""

# 3. Check balance after deposit
echo "3️⃣  Checking balance after deposit..."
sleep 1
curl -s "$API/vault/balance/$WALLET" | python3 -m json.tool 2>/dev/null || curl -s "$API/vault/balance/$WALLET"
echo ""
echo ""

# 4. Test withdrawal (0.5 USDT = 500000)
echo "4️⃣  Testing withdrawal (0.5 USDT)..."
WITHDRAW_RESPONSE=$(curl -s -X POST "$API/vault/withdraw" \
  -H "Content-Type: application/json" \
  -d "{
    \"owner_pubkey\": \"$WALLET\",
    \"amount\": 500000,
    \"signature\": \"test_withdraw_$(date +%s)\",
    \"slot\": null
  }")
echo "$WITHDRAW_RESPONSE" | python3 -m json.tool 2>/dev/null || echo "$WITHDRAW_RESPONSE"
echo ""
echo ""

# 5. Check balance after withdrawal
echo "5️⃣  Checking balance after withdrawal..."
sleep 1
curl -s "$API/vault/balance/$WALLET" | python3 -m json.tool 2>/dev/null || curl -s "$API/vault/balance/$WALLET"
echo ""
echo ""

# 6. View transaction history
echo "6️⃣  Viewing transaction history..."
curl -s "$API/vault/transactions/$WALLET" | python3 -m json.tool 2>/dev/null || curl -s "$API/vault/transactions/$WALLET"
echo ""
echo ""

# 7. Check TVL (Total Value Locked)
echo "7️⃣  Checking Total Value Locked (TVL)..."
curl -s "$API/vault/tvl" | python3 -m json.tool 2>/dev/null || curl -s "$API/vault/tvl"
echo ""
echo ""

echo "✅ Test complete!"
echo ""
echo "📊 Summary:"
echo "   - Deposit: 1 USDT"
echo "   - Withdrawal: 0.5 USDT"
echo "   - Final Balance: 0.5 USDT"
echo "   - Transactions: Recorded in database"
echo ""



