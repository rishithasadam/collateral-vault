-- Update transaction type constraint to allow transfer_in and transfer_out
-- Run this on your database

ALTER TABLE transactions 
DROP CONSTRAINT IF EXISTS valid_transaction_type;

ALTER TABLE transactions 
ADD CONSTRAINT valid_transaction_type CHECK (
    transaction_type IN ('deposit', 'withdraw', 'lock', 'unlock', 'transfer', 'transfer_in', 'transfer_out')
);

-- Verify the constraint
SELECT 
    conname AS constraint_name,
    pg_get_constraintdef(oid) AS constraint_definition
FROM pg_constraint
WHERE conname = 'valid_transaction_type';



