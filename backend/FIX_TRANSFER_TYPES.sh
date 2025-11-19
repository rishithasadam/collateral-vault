#!/bin/bash

# Fix transfer transaction types in database

set -e

echo "🔧 Fixing Transfer Transaction Types..."
echo ""

# Update database constraint
echo "📋 Updating database constraint..."
psql vault_db << 'EOF'
-- Drop old constraint
ALTER TABLE transactions DROP CONSTRAINT IF EXISTS valid_transaction_type;

-- Add new constraint with transfer_in and transfer_out
ALTER TABLE transactions 
ADD CONSTRAINT valid_transaction_type CHECK (
    transaction_type IN ('deposit', 'withdraw', 'lock', 'unlock', 'transfer', 'transfer_in', 'transfer_out')
);

-- Verify
SELECT 
    conname AS constraint_name,
    pg_get_constraintdef(oid) AS constraint_definition
FROM pg_constraint
WHERE conname = 'valid_transaction_type';
EOF

echo ""
echo "✅ Database constraint updated!"
echo ""
echo "Transfer should work now. Try transferring again!"



