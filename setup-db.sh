#!/bin/bash
# Complete database setup script

set -e

echo "📦 Setting up database schema..."

# Create the schema file directly
cat > /tmp/vault_schema.sql << 'SCHEMA_EOF'
-- Collateral Vault System - PostgreSQL Schema

-- Vaults table
CREATE TABLE IF NOT EXISTS vaults (
    id BIGSERIAL PRIMARY KEY,
    owner_pubkey VARCHAR(44) NOT NULL UNIQUE,
    vault_pubkey VARCHAR(44) NOT NULL UNIQUE,
    vault_ata_pubkey VARCHAR(44) NOT NULL UNIQUE,
    usdt_mint_pubkey VARCHAR(44) NOT NULL,
    total_balance BIGINT NOT NULL DEFAULT 0,
    locked_balance BIGINT NOT NULL DEFAULT 0,
    total_deposited BIGINT NOT NULL DEFAULT 0,
    total_withdrawn BIGINT NOT NULL DEFAULT 0,
    created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT NOW(),
    CONSTRAINT valid_balances CHECK (
        locked_balance <= total_balance AND
        total_balance >= 0 AND
        locked_balance >= 0
    )
);

-- Transactions table
CREATE TABLE IF NOT EXISTS transactions (
    id BIGSERIAL PRIMARY KEY,
    vault_id BIGINT NOT NULL REFERENCES vaults(id) ON DELETE CASCADE,
    transaction_type VARCHAR(20) NOT NULL,
    amount BIGINT NOT NULL CHECK (amount > 0),
    signature VARCHAR(88) NOT NULL UNIQUE,
    slot BIGINT,
    block_time TIMESTAMP WITH TIME ZONE,
    from_pubkey VARCHAR(44),
    to_pubkey VARCHAR(44),
    caller_program_pubkey VARCHAR(44),
    created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT NOW(),
    CONSTRAINT valid_transaction_type CHECK (
        transaction_type IN ('deposit', 'withdraw', 'lock', 'unlock', 'transfer')
    )
);

-- Vault authority table
CREATE TABLE IF NOT EXISTS vault_authority (
    id BIGSERIAL PRIMARY KEY,
    vault_auth_pubkey VARCHAR(44) NOT NULL UNIQUE,
    authorized_programs TEXT[] NOT NULL,
    created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT NOW()
);

-- Indexes
CREATE INDEX IF NOT EXISTS idx_vaults_owner ON vaults(owner_pubkey);
CREATE INDEX IF NOT EXISTS idx_vaults_vault_pubkey ON vaults(vault_pubkey);
CREATE INDEX IF NOT EXISTS idx_transactions_vault_id ON transactions(vault_id);
CREATE INDEX IF NOT EXISTS idx_transactions_signature ON transactions(signature);
CREATE INDEX IF NOT EXISTS idx_transactions_type ON transactions(transaction_type);
CREATE INDEX IF NOT EXISTS idx_transactions_created_at ON transactions(created_at DESC);

-- Function to update updated_at
CREATE OR REPLACE FUNCTION update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$$ language 'plpgsql';

-- Triggers
CREATE TRIGGER update_vaults_updated_at BEFORE UPDATE ON vaults
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_vault_authority_updated_at BEFORE UPDATE ON vault_authority
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

-- Views
CREATE OR REPLACE VIEW vault_balances AS
SELECT
    id, owner_pubkey, vault_pubkey, total_balance, locked_balance,
    (total_balance - locked_balance) AS available_balance,
    total_deposited, total_withdrawn, created_at, updated_at
FROM vaults;

CREATE OR REPLACE VIEW transaction_summary AS
SELECT
    v.id AS vault_id, v.owner_pubkey,
    COUNT(t.id) AS total_transactions,
    COUNT(CASE WHEN t.transaction_type = 'deposit' THEN 1 END) AS deposit_count,
    COUNT(CASE WHEN t.transaction_type = 'withdraw' THEN 1 END) AS withdraw_count,
    COUNT(CASE WHEN t.transaction_type = 'lock' THEN 1 END) AS lock_count,
    COUNT(CASE WHEN t.transaction_type = 'unlock' THEN 1 END) AS unlock_count,
    SUM(CASE WHEN t.transaction_type = 'deposit' THEN t.amount ELSE 0 END) AS total_deposited,
    SUM(CASE WHEN t.transaction_type = 'withdraw' THEN t.amount ELSE 0 END) AS total_withdrawn
FROM vaults v
LEFT JOIN transactions t ON v.id = t.vault_id
GROUP BY v.id, v.owner_pubkey;
SCHEMA_EOF

echo "✅ Schema file created at /tmp/vault_schema.sql"

# Apply schema
echo "Applying schema to vault_db..."
psql vault_db -f /tmp/vault_schema.sql

echo ""
echo "✅ Database schema applied successfully!"
echo ""
echo "Verifying tables..."
psql vault_db -c "\dt"

echo ""
echo "✅ Setup complete! Your database is ready."




