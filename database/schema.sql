-- ============================================
-- Collateral Vault System - PostgreSQL Schema
-- ============================================
-- This schema tracks vaults and transactions for the Solana collateral vault system

-- Vaults table: stores user vault information
CREATE TABLE IF NOT EXISTS vaults (
    id BIGSERIAL PRIMARY KEY,
    owner_pubkey VARCHAR(44) NOT NULL UNIQUE, -- Base58 encoded Solana pubkey
    vault_pubkey VARCHAR(44) NOT NULL UNIQUE, -- PDA vault account pubkey
    vault_ata_pubkey VARCHAR(44) NOT NULL UNIQUE, -- Associated token account pubkey
    usdt_mint_pubkey VARCHAR(44) NOT NULL, -- USDT mint address
    total_balance BIGINT NOT NULL DEFAULT 0, -- Total USDT balance (in smallest unit, 6 decimals)
    locked_balance BIGINT NOT NULL DEFAULT 0, -- Locked USDT balance
    total_deposited BIGINT NOT NULL DEFAULT 0, -- Lifetime deposits
    total_withdrawn BIGINT NOT NULL DEFAULT 0, -- Lifetime withdrawals
    created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT NOW(),
    
    -- Computed column for available balance
    CONSTRAINT valid_balances CHECK (
        locked_balance <= total_balance AND
        total_balance >= 0 AND
        locked_balance >= 0
    )
);

-- Transactions table: tracks all vault operations
CREATE TABLE IF NOT EXISTS transactions (
    id BIGSERIAL PRIMARY KEY,
    vault_id BIGINT NOT NULL REFERENCES vaults(id) ON DELETE CASCADE,
    transaction_type VARCHAR(20) NOT NULL, -- 'deposit', 'withdraw', 'lock', 'unlock', 'transfer'
    amount BIGINT NOT NULL CHECK (amount > 0),
    signature VARCHAR(88) NOT NULL UNIQUE, -- Solana transaction signature
    slot BIGINT, -- Solana slot number
    block_time TIMESTAMP WITH TIME ZONE, -- Block timestamp
    from_pubkey VARCHAR(44), -- Source pubkey (for transfers)
    to_pubkey VARCHAR(44), -- Destination pubkey (for transfers)
    caller_program_pubkey VARCHAR(44), -- Program that initiated the action (for lock/unlock)
    created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT NOW(),
    
    CONSTRAINT valid_transaction_type CHECK (
        transaction_type IN ('deposit', 'withdraw', 'lock', 'unlock', 'transfer', 'transfer_in', 'transfer_out')
    )
);

-- Vault authority table: tracks authorized programs
CREATE TABLE IF NOT EXISTS vault_authority (
    id BIGSERIAL PRIMARY KEY,
    vault_auth_pubkey VARCHAR(44) NOT NULL UNIQUE,
    authorized_programs TEXT[] NOT NULL, -- Array of authorized program pubkeys
    created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT NOW()
);

-- Indexes for performance
CREATE INDEX IF NOT EXISTS idx_vaults_owner ON vaults(owner_pubkey);
CREATE INDEX IF NOT EXISTS idx_vaults_vault_pubkey ON vaults(vault_pubkey);
CREATE INDEX IF NOT EXISTS idx_transactions_vault_id ON transactions(vault_id);
CREATE INDEX IF NOT EXISTS idx_transactions_signature ON transactions(signature);
CREATE INDEX IF NOT EXISTS idx_transactions_type ON transactions(transaction_type);
CREATE INDEX IF NOT EXISTS idx_transactions_created_at ON transactions(created_at DESC);

-- Function to update updated_at timestamp
CREATE OR REPLACE FUNCTION update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$$ language 'plpgsql';

-- Triggers to auto-update updated_at
CREATE TRIGGER update_vaults_updated_at BEFORE UPDATE ON vaults
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_vault_authority_updated_at BEFORE UPDATE ON vault_authority
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

-- View for vault balances with computed available balance
CREATE OR REPLACE VIEW vault_balances AS
SELECT
    id,
    owner_pubkey,
    vault_pubkey,
    total_balance,
    locked_balance,
    (total_balance - locked_balance) AS available_balance,
    total_deposited,
    total_withdrawn,
    created_at,
    updated_at
FROM vaults;

-- View for transaction summary by vault
CREATE OR REPLACE VIEW transaction_summary AS
SELECT
    v.id AS vault_id,
    v.owner_pubkey,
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


