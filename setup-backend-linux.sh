#!/bin/bash
# Complete Backend Setup Script for Linux
# Run: bash setup-backend-linux.sh

set -e

cd ~/solana-projects/collateral_vault

echo "🔧 Creating complete backend structure..."

# Create directories
mkdir -p backend/src backend/migrations

echo "✅ Directories created"

# Create Cargo.toml
cat > backend/Cargo.toml << 'EOF'
[package]
name = "vault-backend"
version = "0.1.0"
edition = "2021"

[dependencies]
axum = { version = "0.7", features = ["ws"] }
tokio = { version = "1", features = ["full"] }
tower = "0.4"
tower-http = { version = "0.5", features = ["cors"] }
serde = { version = "1.0", features = ["derive"] }
serde_json = "1.0"
sqlx = { version = "0.7", features = ["runtime-tokio-native-tls", "postgres", "chrono", "migrate"] }
chrono = { version = "0.4", features = ["serde"] }
anyhow = "1.0"
thiserror = "1.0"
dotenv = "0.15"
tracing = "0.1"
tracing-subscriber = "0.3"
solana-client = "1.18"
solana-sdk = "1.18"
bs58 = "0.5"
spl-token = "4.0"
spl-associated-token-account = "2.1"
futures-util = "0.3"

[dev-dependencies]
tokio-test = "0.4"
EOF

echo "✅ Created Cargo.toml"

# Create lib.rs
cat > backend/src/lib.rs << 'EOF'
// Library module for shared types and utilities
pub mod types;
pub mod error;
pub mod vault_manager;
pub mod balance_tracker;
pub mod cpi_manager;
pub mod transaction_builder;
pub mod vault_monitor;

pub use types::*;
pub use error::*;
pub use vault_manager::VaultManager;
pub use balance_tracker::BalanceTracker;
pub use cpi_manager::CPIManager;
pub use transaction_builder::TransactionBuilder;
pub use vault_monitor::{VaultMonitor, VaultMetrics};
EOF

echo "✅ Created lib.rs"

# Create error.rs
cat > backend/src/error.rs << 'EOF'
use thiserror::Error;

#[derive(Error, Debug)]
pub enum VaultError {
    #[error("Database error: {0}")]
    Database(#[from] sqlx::Error),
    
    #[error("Invalid pubkey format")]
    InvalidPubkey,
    
    #[error("Insufficient balance")]
    InsufficientBalance,
    
    #[error("Vault not found")]
    VaultNotFound,
    
    #[error("Unknown error: {0}")]
    Unknown(String),
}
EOF

echo "✅ Created error.rs"

# Create types.rs
cat > backend/src/types.rs << 'EOF'
use serde::{Deserialize, Serialize};
use sqlx::FromRow;

/// Vault balance information
#[derive(Debug, Serialize, Deserialize, Clone, FromRow)]
pub struct VaultBalance {
    pub owner_pubkey: String,
    pub vault_pubkey: String,
    pub total_balance: i64,
    pub locked_balance: i64,
    pub available_balance: i64,
    pub total_deposited: i64,
    pub total_withdrawn: i64,
}

/// Transaction record
#[derive(Debug, Serialize, Deserialize, FromRow)]
pub struct Transaction {
    pub id: i64,
    pub vault_id: i64,
    pub transaction_type: String,
    pub amount: i64,
    pub signature: String,
    pub slot: Option<i64>,
    pub block_time: Option<chrono::DateTime<chrono::Utc>>,
}
EOF

echo "✅ Created types.rs"

# Create vault_manager.rs
cat > backend/src/vault_manager.rs << 'EOF'
//! Vault Manager Service
//! 
//! Manages vault lifecycle, deposits, withdrawals, and state queries

use super::types::VaultBalance;
use super::error::VaultError;
use sqlx::PgPool;
use solana_client::rpc_client::RpcClient;
use solana_sdk::pubkey::Pubkey;
use std::str::FromStr;
use sqlx::Error as SqlxError;

/// Vault Manager handles all vault operations
pub struct VaultManager {
    db: PgPool,
    rpc_client: RpcClient,
    program_id: Pubkey,
}

impl VaultManager {
    /// Create a new VaultManager
    pub fn new(db: PgPool, rpc_url: String, program_id: String) -> Result<Self, VaultError> {
        let rpc_client = RpcClient::new(rpc_url);
        let program_id = Pubkey::from_str(&program_id)
            .map_err(|_| VaultError::InvalidPubkey)?;
        
        Ok(Self {
            db,
            rpc_client,
            program_id,
        })
    }

    /// Initialize a new vault for a user
    pub async fn initialize_vault(&self, owner_pubkey: &str) -> Result<String, VaultError> {
        // Derive vault PDA
        let owner = Pubkey::from_str(owner_pubkey)
            .map_err(|_| VaultError::InvalidPubkey)?;
        
        let (vault_pda, _) = Pubkey::find_program_address(
            &[b"vault", owner.as_ref()],
            &self.program_id,
        );

        // Check if vault already exists in database
        let existing = sqlx::query!(
            "SELECT id FROM vaults WHERE owner_pubkey = $1",
            owner_pubkey
        )
        .fetch_optional(&self.db)
        .await
        .map_err(|e| VaultError::Database(e))?;

        if existing.is_some() {
            return Err(VaultError::VaultNotFound); // Vault already exists
        }

        // Create vault record in database
        sqlx::query!(
            r#"
            INSERT INTO vaults (owner_pubkey, vault_pubkey, vault_ata_pubkey, usdt_mint_pubkey, total_balance, locked_balance, total_deposited, total_withdrawn)
            VALUES ($1, $2, $3, $4, 0, 0, 0, 0)
            "#,
            owner_pubkey,
            vault_pda.to_string(),
            "", // Will be set after on-chain initialization
            "EPjFWdd5AufqSSqeM2qN1xzybapC8G4wEGGkZwyTDt1v" // USDT mint
        )
        .execute(&self.db)
        .await
        .map_err(|e| VaultError::Database(e))?;

        Ok(vault_pda.to_string())
    }

    /// Get vault balance for a user
    pub async fn get_vault_balance(&self, owner_pubkey: &str) -> Result<VaultBalance, VaultError> {
        let result = sqlx::query_as!(
            VaultBalance,
            r#"
            SELECT 
                owner_pubkey,
                vault_pubkey,
                total_balance,
                locked_balance,
                (total_balance - locked_balance) as available_balance,
                total_deposited,
                total_withdrawn
            FROM vaults
            WHERE owner_pubkey = $1
            "#,
            owner_pubkey
        )
        .fetch_optional(&self.db)
        .await
        .map_err(|e| VaultError::Database(e))?;

        result.ok_or(VaultError::VaultNotFound)
    }

    /// Record a deposit transaction
    pub async fn record_deposit(
        &self,
        owner_pubkey: &str,
        amount: i64,
        signature: &str,
        slot: Option<i64>,
    ) -> Result<(), VaultError> {
        let mut tx = self.db.begin().await?;

        // Get or create vault
        let vault_id = sqlx::query!(
            r#"
            INSERT INTO vaults (owner_pubkey, vault_pubkey, vault_ata_pubkey, usdt_mint_pubkey, total_balance, total_deposited)
            VALUES ($1, $2, $3, $4, $5, $5)
            ON CONFLICT (owner_pubkey) 
            DO UPDATE SET 
                total_balance = vaults.total_balance + EXCLUDED.total_balance,
                total_deposited = vaults.total_deposited + EXCLUDED.total_balance,
                updated_at = NOW()
            RETURNING id
            "#,
            owner_pubkey,
            "", // vault_pubkey
            "", // vault_ata_pubkey
            "EPjFWdd5AufqSSqeM2qN1xzybapC8G4wEGGkZwyTDt1v",
            amount
        )
        .fetch_one(&mut *tx)
        .await?;

        // Record transaction
        sqlx::query!(
            r#"
            INSERT INTO transactions (vault_id, transaction_type, amount, signature, slot)
            VALUES ($1, 'deposit', $2, $3, $4)
            "#,
            vault_id.id,
            amount,
            signature,
            slot
        )
        .execute(&mut *tx)
        .await?;

        tx.commit().await?;
        Ok(())
    }

    /// Record a withdrawal transaction
    pub async fn record_withdrawal(
        &self,
        owner_pubkey: &str,
        amount: i64,
        signature: &str,
        slot: Option<i64>,
    ) -> Result<(), VaultError> {
        let mut tx = self.db.begin().await?;

        // Check available balance
        let vault = sqlx::query!(
            r#"
            SELECT id, total_balance, locked_balance, (total_balance - locked_balance) as available_balance
            FROM vaults
            WHERE owner_pubkey = $1
            FOR UPDATE
            "#,
            owner_pubkey
        )
        .fetch_optional(&mut *tx)
        .await?;

        let vault = vault.ok_or(VaultError::VaultNotFound)?;
        let available = vault.available_balance.unwrap_or(0);
        
        if available < amount {
            return Err(VaultError::InsufficientBalance);
        }

        // Update vault
        sqlx::query!(
            r#"
            UPDATE vaults
            SET 
                total_balance = total_balance - $1,
                total_withdrawn = total_withdrawn + $1,
                updated_at = NOW()
            WHERE id = $2
            "#,
            amount,
            vault.id
        )
        .execute(&mut *tx)
        .await?;

        // Record transaction
        sqlx::query!(
            r#"
            INSERT INTO transactions (vault_id, transaction_type, amount, signature, slot)
            VALUES ($1, 'withdraw', $2, $3, $4)
            "#,
            vault.id,
            amount,
            signature,
            slot
        )
        .execute(&mut *tx)
        .await?;

        tx.commit().await?;
        Ok(())
    }

    /// Get transaction history for a user
    pub async fn get_transactions(
        &self,
        owner_pubkey: &str,
        limit: Option<i64>,
    ) -> Result<Vec<crate::types::Transaction>, VaultError> {
        let limit = limit.unwrap_or(100);
        
        let transactions = sqlx::query_as!(
            crate::types::Transaction,
            r#"
            SELECT 
                t.id,
                t.vault_id,
                t.transaction_type,
                t.amount,
                t.signature,
                t.slot,
                t.block_time
            FROM transactions t
            JOIN vaults v ON t.vault_id = v.id
            WHERE v.owner_pubkey = $1
            ORDER BY t.created_at DESC
            LIMIT $2
            "#,
            owner_pubkey,
            limit
        )
        .fetch_all(&self.db)
        .await
        .map_err(|e| VaultError::Database(e))?;

        Ok(transactions)
    }
}
EOF

echo "✅ Created vault_manager.rs"

# Create balance_tracker.rs
cat > backend/src/balance_tracker.rs << 'EOF'
//! Balance Tracker Service
//! 
//! Monitors vault balances, calculates available balance, and reconciles on-chain state

use super::error::VaultError;
use sqlx::PgPool;
use solana_client::rpc_client::RpcClient;
use solana_sdk::pubkey::Pubkey;
use std::str::FromStr;
use tokio::time::{interval, Duration};

/// Balance Tracker monitors vault balances in real-time
pub struct BalanceTracker {
    db: PgPool,
    rpc_client: RpcClient,
    program_id: Pubkey,
}

impl BalanceTracker {
    /// Create a new BalanceTracker
    pub fn new(db: PgPool, rpc_url: String, program_id: String) -> Result<Self, VaultError> {
        let rpc_client = RpcClient::new(rpc_url);
        let program_id = Pubkey::from_str(&program_id)
            .map_err(|_| VaultError::InvalidPubkey)?;
        
        Ok(Self {
            db,
            rpc_client,
            program_id,
        })
    }

    /// Calculate available balance for a vault
    pub async fn calculate_available_balance(
        &self,
        owner_pubkey: &str,
    ) -> Result<i64, VaultError> {
        let vault = sqlx::query!(
            r#"
            SELECT total_balance, locked_balance
            FROM vaults
            WHERE owner_pubkey = $1
            "#,
            owner_pubkey
        )
        .fetch_optional(&self.db)
        .await
        .map_err(|e| VaultError::Database(e))?;

        let vault = vault.ok_or(VaultError::VaultNotFound)?;
        let available = vault.total_balance - vault.locked_balance;
        Ok(available.max(0))
    }

    /// Reconcile on-chain vs off-chain state
    pub async fn reconcile_vault(&self, owner_pubkey: &str) -> Result<(), VaultError> {
        // Fetch on-chain vault state
        let owner = Pubkey::from_str(owner_pubkey)
            .map_err(|_| VaultError::InvalidPubkey)?;
        
        let (vault_pda, _) = Pubkey::find_program_address(
            &[b"vault", owner.as_ref()],
            &self.program_id,
        );

        // TODO: Fetch actual on-chain account data using RPC
        // This requires deserializing the CollateralVault account
        
        // Compare with database state
        // Update database if discrepancy found
        
        Ok(())
    }

    /// Start continuous monitoring
    pub async fn start_monitoring(&self, interval_secs: u64) {
        let mut interval = interval(Duration::from_secs(interval_secs));
        
        loop {
            interval.tick().await;
            
            // Monitor all vaults
            if let Err(e) = self.monitor_all_vaults().await {
                eprintln!("Error monitoring vaults: {}", e);
            }
        }
    }

    /// Monitor all vaults
    async fn monitor_all_vaults(&self) -> Result<(), VaultError> {
        let vaults = sqlx::query!(
            "SELECT owner_pubkey FROM vaults"
        )
        .fetch_all(&self.db)
        .await
        .map_err(|e| VaultError::Database(e))?;

        for vault in vaults {
            if let Err(e) = self.reconcile_vault(&vault.owner_pubkey).await {
                eprintln!("Error reconciling vault {}: {}", vault.owner_pubkey, e);
            }
        }

        Ok(())
    }

    /// Alert on low balances
    pub async fn check_low_balances(&self, threshold: i64) -> Result<Vec<String>, VaultError> {
        let low_balance_vaults = sqlx::query!(
            r#"
            SELECT owner_pubkey
            FROM vaults
            WHERE (total_balance - locked_balance) < $1
            "#,
            threshold
        )
        .fetch_all(&self.db)
        .await
        .map_err(|e| VaultError::Database(e))?;

        Ok(low_balance_vaults.iter().map(|v| v.owner_pubkey.clone()).collect())
    }

    /// Get total value locked (TVL)
    pub async fn get_tvl(&self) -> Result<i64, VaultError> {
        let result = sqlx::query!(
            "SELECT COALESCE(SUM(total_balance), 0) as tvl FROM vaults"
        )
        .fetch_one(&self.db)
        .await
        .map_err(|e| VaultError::Database(e))?;

        Ok(result.tvl.unwrap_or(0))
    }
}
EOF

echo "✅ Created balance_tracker.rs"

# Create cpi_manager.rs
cat > backend/src/cpi_manager.rs << 'EOF'
//! CPI Manager Service
//! 
//! Handles cross-program invocations for locking/unlocking collateral

use super::error::VaultError;
use solana_client::rpc_client::RpcClient;
use solana_sdk::{
    pubkey::Pubkey,
    instruction::{Instruction, AccountMeta},
    transaction::Transaction,
    system_program,
};
use std::str::FromStr;

/// CPI Manager handles cross-program invocations
pub struct CPIManager {
    rpc_client: RpcClient,
    program_id: Pubkey,
}

impl CPIManager {
    /// Create a new CPIManager
    pub fn new(rpc_url: String, program_id: String) -> Result<Self, VaultError> {
        let rpc_client = RpcClient::new(rpc_url);
        let program_id = Pubkey::from_str(&program_id)
            .map_err(|_| VaultError::InvalidPubkey)?;
        
        Ok(Self {
            rpc_client,
            program_id,
        })
    }

    /// Build lock collateral instruction (for use by authorized programs)
    pub fn build_lock_instruction(
        &self,
        owner_pubkey: &str,
        amount: u64,
        caller_program: Pubkey,
    ) -> Result<Instruction, VaultError> {
        let owner = Pubkey::from_str(owner_pubkey)
            .map_err(|_| VaultError::InvalidPubkey)?;
        
        let (vault_pda, vault_bump) = Pubkey::find_program_address(
            &[b"vault", owner.as_ref()],
            &self.program_id,
        );

        let (vault_auth_pda, _) = Pubkey::find_program_address(
            &[b"vault-auth"],
            &self.program_id,
        );

        // Build instruction data
        let mut data = vec![];
        // Anchor discriminator for lock_collateral (8 bytes)
        // This should match the actual discriminator from your program
        data.extend_from_slice(&[0u8; 8]); // Placeholder
        data.extend_from_slice(&amount.to_le_bytes());

        Ok(Instruction {
            program_id: self.program_id,
            accounts: vec![
                AccountMeta::new_readonly(caller_program, false),
                AccountMeta::new(vault_pda, false),
                AccountMeta::new_readonly(owner, false),
                AccountMeta::new_readonly(vault_auth_pda, false),
            ],
            data,
        })
    }

    /// Build unlock collateral instruction
    pub fn build_unlock_instruction(
        &self,
        owner_pubkey: &str,
        amount: u64,
        caller_program: Pubkey,
    ) -> Result<Instruction, VaultError> {
        // Similar to build_lock_instruction but for unlock
        self.build_lock_instruction(owner_pubkey, amount, caller_program)
    }

    /// Verify caller program is authorized
    pub async fn is_authorized(&self, caller_program: &Pubkey) -> Result<bool, VaultError> {
        // Fetch VaultAuthority account from on-chain
        let (vault_auth_pda, _) = Pubkey::find_program_address(
            &[b"vault-auth"],
            &self.program_id,
        );

        // TODO: Fetch and deserialize VaultAuthority account
        // Check if caller_program is in authorized_programs list
        
        Ok(false) // Placeholder
    }
}
EOF

echo "✅ Created cpi_manager.rs"

# Create transaction_builder.rs
cat > backend/src/transaction_builder.rs << 'EOF'
//! Transaction Builder Service
//! 
//! Builds Solana transactions for vault operations

use crate::error::VaultError;
use solana_sdk::{
    pubkey::Pubkey,
    instruction::{Instruction, AccountMeta},
    transaction::Transaction,
    system_program,
    compute_budget::ComputeBudgetInstruction,
};
use solana_client::rpc_client::RpcClient;
use std::str::FromStr;

/// Transaction Builder creates Solana transactions for vault operations
pub struct TransactionBuilder {
    rpc_client: RpcClient,
    program_id: Pubkey,
    usdt_mint: Pubkey,
}

impl TransactionBuilder {
    /// Create a new TransactionBuilder
    pub fn new(
        rpc_url: String,
        program_id: String,
        usdt_mint: String,
    ) -> Result<Self, VaultError> {
        let rpc_client = RpcClient::new(rpc_url);
        let program_id = Pubkey::from_str(&program_id)
            .map_err(|_| VaultError::InvalidPubkey)?;
        let usdt_mint = Pubkey::from_str(&usdt_mint)
            .map_err(|_| VaultError::InvalidPubkey)?;
        
        Ok(Self {
            rpc_client,
            program_id,
            usdt_mint,
        })
    }

    /// Build deposit transaction
    pub fn build_deposit_transaction(
        &self,
        owner: &Pubkey,
        amount: u64,
    ) -> Result<Vec<Instruction>, VaultError> {
        let (vault_pda, _) = Pubkey::find_program_address(
            &[b"vault", owner.as_ref()],
            &self.program_id,
        );

        let (vault_ata_pda, _) = Pubkey::find_program_address(
            &[b"vault-ata", vault_pda.as_ref()],
            &self.program_id,
        );

        // Get user's USDT token account
        let user_ata = spl_associated_token_account::get_associated_token_address(
            owner,
            &self.usdt_mint,
        );

        // Build deposit instruction
        // Note: This is a simplified version. In production, you'd use Anchor's instruction builder
        let mut data = vec![];
        // Anchor discriminator (8 bytes) + amount (8 bytes)
        data.extend_from_slice(&[0u8; 8]); // Placeholder for discriminator
        data.extend_from_slice(&amount.to_le_bytes());

        let instruction = Instruction {
            program_id: self.program_id,
            accounts: vec![
                AccountMeta::new(*owner, true),
                AccountMeta::new(vault_pda, false),
                AccountMeta::new(vault_ata_pda, false),
                AccountMeta::new(user_ata, false),
                AccountMeta::new_readonly(self.usdt_mint, false),
                AccountMeta::new_readonly(spl_token::id(), false),
            ],
            data,
        };

        // Add compute budget for better transaction success
        let compute_budget = ComputeBudgetInstruction::set_compute_unit_limit(200_000);

        Ok(vec![compute_budget, instruction])
    }

    /// Build withdraw transaction
    pub fn build_withdraw_transaction(
        &self,
        owner: &Pubkey,
        amount: u64,
    ) -> Result<Vec<Instruction>, VaultError> {
        // Similar structure to deposit but for withdrawal
        self.build_deposit_transaction(owner, amount)
    }

    /// Build initialize vault transaction
    pub fn build_initialize_transaction(
        &self,
        owner: &Pubkey,
    ) -> Result<Vec<Instruction>, VaultError> {
        let (vault_pda, _) = Pubkey::find_program_address(
            &[b"vault", owner.as_ref()],
            &self.program_id,
        );

        let (vault_ata_pda, _) = Pubkey::find_program_address(
            &[b"vault-ata", vault_pda.as_ref()],
            &self.program_id,
        );

        // Build initialize instruction
        let mut data = vec![];
        data.extend_from_slice(&[0u8; 8]); // Placeholder for discriminator

        let instruction = Instruction {
            program_id: self.program_id,
            accounts: vec![
                AccountMeta::new(*owner, true),
                AccountMeta::new(vault_pda, false),
                AccountMeta::new(vault_ata_pda, false),
                AccountMeta::new_readonly(self.usdt_mint, false),
                AccountMeta::new_readonly(system_program::id(), false),
                AccountMeta::new_readonly(spl_token::id(), false),
                AccountMeta::new_readonly(spl_associated_token_account::id(), false),
            ],
            data,
        };

        Ok(vec![instruction])
    }
}
EOF

echo "✅ Created transaction_builder.rs"

# Create vault_monitor.rs
cat > backend/src/vault_monitor.rs << 'EOF'
//! Vault Monitor Service
//! 
//! Continuously monitors vaults for security and analytics

use super::error::VaultError;
use sqlx::PgPool;
use solana_client::rpc_client::RpcClient;
use solana_sdk::pubkey::Pubkey;
use std::str::FromStr;
use tokio::time::{interval, Duration};
use std::collections::HashMap;

/// Vault Monitor continuously monitors all vaults
pub struct VaultMonitor {
    db: PgPool,
    rpc_client: RpcClient,
    program_id: Pubkey,
    alert_threshold: i64,
}

#[derive(Debug, Clone)]
pub struct VaultMetrics {
    pub total_vaults: i64,
    pub total_value_locked: i64,
    pub total_locked: i64,
    pub total_available: i64,
    pub average_balance: f64,
}

impl VaultMonitor {
    /// Create a new VaultMonitor
    pub fn new(
        db: PgPool,
        rpc_url: String,
        program_id: String,
        alert_threshold: i64,
    ) -> Result<Self, VaultError> {
        let rpc_client = RpcClient::new(rpc_url);
        let program_id = Pubkey::from_str(&program_id)
            .map_err(|_| VaultError::InvalidPubkey)?;
        
        Ok(Self {
            db,
            rpc_client,
            program_id,
            alert_threshold,
        })
    }

    /// Start monitoring loop
    pub async fn start_monitoring(&self, interval_secs: u64) {
        let mut interval = interval(Duration::from_secs(interval_secs));
        
        loop {
            interval.tick().await;
            
            if let Err(e) = self.monitor_cycle().await {
                eprintln!("Error in monitor cycle: {}", e);
            }
        }
    }

    /// Single monitoring cycle
    async fn monitor_cycle(&self) -> Result<(), VaultError> {
        // Check for unauthorized access attempts
        self.detect_unauthorized_access().await?;
        
        // Track TVL
        let tvl = self.get_tvl().await?;
        println!("TVL: {} USDT", tvl as f64 / 1_000_000.0);
        
        // Alert on unusual activity
        self.check_unusual_activity().await?;
        
        Ok(())
    }

    /// Detect unauthorized access attempts
    async fn detect_unauthorized_access(&self) -> Result<(), VaultError> {
        // Check for failed transactions
        let failed_txs = sqlx::query!(
            r#"
            SELECT COUNT(*) as count
            FROM transactions
            WHERE created_at > NOW() - INTERVAL '1 hour'
            AND signature LIKE 'failed%'
            "#,
        )
        .fetch_one(&self.db)
        .await
        .map_err(|e| VaultError::Database(e))?;

        if failed_txs.count.unwrap_or(0) > 100 {
            eprintln!("⚠️  WARNING: High number of failed transactions detected!");
        }

        Ok(())
    }

    /// Check for unusual activity
    async fn check_unusual_activity(&self) -> Result<(), VaultError> {
        // Check for large withdrawals
        let large_withdrawals = sqlx::query!(
            r#"
            SELECT owner_pubkey, amount
            FROM transactions t
            JOIN vaults v ON t.vault_id = v.id
            WHERE t.transaction_type = 'withdraw'
            AND t.amount > 1000000000
            AND t.created_at > NOW() - INTERVAL '1 hour'
            "#,
        )
        .fetch_all(&self.db)
        .await
        .map_err(|e| VaultError::Database(e))?;

        for withdrawal in large_withdrawals {
            println!("⚠️  Large withdrawal detected: {} USDT from {}", 
                withdrawal.amount as f64 / 1_000_000.0,
                withdrawal.owner_pubkey);
        }

        Ok(())
    }

    /// Get total value locked
    pub async fn get_tvl(&self) -> Result<i64, VaultError> {
        let result = sqlx::query!(
            "SELECT COALESCE(SUM(total_balance), 0) as tvl FROM vaults"
        )
        .fetch_one(&self.db)
        .await
        .map_err(|e| VaultError::Database(e))?;

        Ok(result.tvl.unwrap_or(0))
    }

    /// Get vault metrics
    pub async fn get_metrics(&self) -> Result<VaultMetrics, VaultError> {
        let stats = sqlx::query!(
            r#"
            SELECT 
                COUNT(*) as total_vaults,
                COALESCE(SUM(total_balance), 0) as total_value_locked,
                COALESCE(SUM(locked_balance), 0) as total_locked,
                COALESCE(SUM(total_balance - locked_balance), 0) as total_available,
                COALESCE(AVG(total_balance), 0) as average_balance
            FROM vaults
            "#
        )
        .fetch_one(&self.db)
        .await
        .map_err(|e| VaultError::Database(e))?;

        Ok(VaultMetrics {
            total_vaults: stats.total_vaults.unwrap_or(0),
            total_value_locked: stats.total_value_locked.unwrap_or(0),
            total_locked: stats.total_locked.unwrap_or(0),
            total_available: stats.total_available.unwrap_or(0),
            average_balance: stats.average_balance.unwrap_or(0.0) as f64,
        })
    }

    /// Track deposit/withdrawal flows
    pub async fn get_flow_metrics(&self, hours: i64) -> Result<HashMap<String, i64>, VaultError> {
        let flows = sqlx::query!(
            r#"
            SELECT 
                transaction_type,
                COALESCE(SUM(amount), 0) as total
            FROM transactions
            WHERE created_at > NOW() - INTERVAL '1 hour' * $1
            GROUP BY transaction_type
            "#,
            hours
        )
        .fetch_all(&self.db)
        .await
        .map_err(|e| VaultError::Database(e))?;

        let mut result = HashMap::new();
        for flow in flows {
            result.insert(
                flow.transaction_type,
                flow.total.unwrap_or(0),
            );
        }

        Ok(result)
    }
}
EOF

echo "✅ Created vault_monitor.rs"

# Create main.rs
cat > backend/src/main.rs << 'EOF'
use axum::{
    extract::{Path, Query, State, WebSocketUpgrade},
    http::StatusCode,
    response::{Json, Response},
    routing::{get, post},
    Router,
};
use chrono::{DateTime, Utc};
use serde::{Deserialize, Serialize};
use sqlx::PgPool;
use std::sync::Arc;
use tower_http::cors::CorsLayer;
// Use the library modules
use vault_backend::*;

/// Application state containing database connection pool and services
#[derive(Clone)]
struct AppState {
    db: PgPool,
    vault_manager: Arc<VaultManager>,
    balance_tracker: Arc<BalanceTracker>,
    cpi_manager: Arc<CPIManager>,
    transaction_builder: Arc<TransactionBuilder>,
    vault_monitor: Arc<VaultMonitor>,
}

/// Request/Response types
#[derive(Debug, Deserialize)]
struct DepositRequest {
    owner_pubkey: String,
    amount: i64,
    signature: String,
    slot: Option<i64>,
    block_time: Option<DateTime<Utc>>,
}

#[derive(Debug, Deserialize)]
struct WithdrawRequest {
    owner_pubkey: String,
    amount: i64,
    signature: String,
    slot: Option<i64>,
    block_time: Option<DateTime<Utc>>,
}

#[derive(Debug, Deserialize)]
struct InitializeRequest {
    owner_pubkey: String,
}

#[derive(Debug, Serialize)]
struct VaultBalance {
    owner_pubkey: String,
    vault_pubkey: String,
    total_balance: i64,
    locked_balance: i64,
    available_balance: i64,
    total_deposited: i64,
    total_withdrawn: i64,
    created_at: DateTime<Utc>,
    updated_at: DateTime<Utc>,
}

#[derive(Debug, Serialize)]
struct TransactionResponse {
    id: i64,
    transaction_type: String,
    amount: i64,
    signature: String,
    slot: Option<i64>,
    block_time: Option<DateTime<Utc>>,
    created_at: DateTime<Utc>,
}

#[derive(Debug, Serialize)]
struct TVLResponse {
    total_value_locked: i64,
    total_locked: i64,
    total_available: i64,
    total_vaults: i64,
}

#[derive(Debug, Serialize)]
struct ApiResponse<T> {
    success: bool,
    data: Option<T>,
    error: Option<String>,
}

/// GET /vault/balance/:owner_pubkey
/// Retrieve vault balance for a given owner
async fn get_vault_balance(
    State(state): State<AppState>,
    Path(owner_pubkey): Path<String>,
) -> Result<Json<ApiResponse<VaultBalance>>, StatusCode> {
    match state.vault_manager.get_vault_balance(&owner_pubkey).await {
        Ok(balance) => {
            // Convert to response format
            let result = sqlx::query_as!(
                VaultBalance,
                r#"
                SELECT 
                    owner_pubkey,
                    vault_pubkey,
                    total_balance,
                    locked_balance,
                    (total_balance - locked_balance) as available_balance,
                    total_deposited,
                    total_withdrawn,
                    created_at,
                    updated_at
                FROM vaults
                WHERE owner_pubkey = $1
                "#,
                owner_pubkey
            )
            .fetch_optional(&state.db)
            .await
            .map_err(|_| StatusCode::INTERNAL_SERVER_ERROR)?;

            match result {
                Some(balance) => Ok(Json(ApiResponse {
                    success: true,
                    data: Some(balance),
                    error: None,
                })),
                None => Ok(Json(ApiResponse {
                    success: false,
                    data: None,
                    error: Some("Vault not found".to_string()),
                })),
            }
        }
        Err(_) => Ok(Json(ApiResponse {
            success: false,
            data: None,
            error: Some("Vault not found".to_string()),
        })),
    }
}

/// POST /vault/initialize
/// Initialize a new vault for a user
async fn initialize_vault(
    State(state): State<AppState>,
    Json(payload): Json<InitializeRequest>,
) -> Result<Json<ApiResponse<String>>, StatusCode> {
    if payload.owner_pubkey.len() != 44 {
        return Ok(Json(ApiResponse {
            success: false,
            data: None,
            error: Some("Invalid owner_pubkey format".to_string()),
        }));
    }

    match state.vault_manager.initialize_vault(&payload.owner_pubkey).await {
        Ok(vault_pubkey) => Ok(Json(ApiResponse {
            success: true,
            data: Some(format!("Vault initialized: {}", vault_pubkey)),
            error: None,
        })),
        Err(e) => Ok(Json(ApiResponse {
            success: false,
            data: None,
            error: Some(format!("Failed to initialize vault: {:?}", e)),
        })),
    }
}

/// POST /vault/deposit
/// Record a deposit transaction
async fn deposit(
    State(state): State<AppState>,
    Json(payload): Json<DepositRequest>,
) -> Result<Json<ApiResponse<String>>, StatusCode> {
    if payload.owner_pubkey.len() != 44 || payload.amount <= 0 {
        return Ok(Json(ApiResponse {
            success: false,
            data: None,
            error: Some("Invalid owner_pubkey or amount".to_string()),
        }));
    }

    match state.vault_manager
        .record_deposit(
            &payload.owner_pubkey,
            payload.amount,
            &payload.signature,
            payload.slot,
        )
        .await
    {
        Ok(_) => Ok(Json(ApiResponse {
            success: true,
            data: Some("Deposit recorded successfully".to_string()),
            error: None,
        })),
        Err(e) => Ok(Json(ApiResponse {
            success: false,
            data: None,
            error: Some(format!("Failed to record deposit: {:?}", e)),
        })),
    }
}

/// POST /vault/withdraw
/// Record a withdrawal transaction
async fn withdraw(
    State(state): State<AppState>,
    Json(payload): Json<WithdrawRequest>,
) -> Result<Json<ApiResponse<String>>, StatusCode> {
    if payload.owner_pubkey.len() != 44 || payload.amount <= 0 {
        return Ok(Json(ApiResponse {
            success: false,
            data: None,
            error: Some("Invalid owner_pubkey or amount".to_string()),
        }));
    }

    match state.vault_manager
        .record_withdrawal(
            &payload.owner_pubkey,
            payload.amount,
            &payload.signature,
            payload.slot,
        )
        .await
    {
        Ok(_) => Ok(Json(ApiResponse {
            success: true,
            data: Some("Withdrawal recorded successfully".to_string()),
            error: None,
        })),
        Err(e) => Ok(Json(ApiResponse {
            success: false,
            data: None,
            error: Some(format!("Failed to record withdrawal: {:?}", e)),
        })),
    }
}

/// GET /vault/transactions/:owner_pubkey
/// Get transaction history for a user
async fn get_transactions(
    State(state): State<AppState>,
    Path(owner_pubkey): Path<String>,
    Query(params): Query<std::collections::HashMap<String, String>>,
) -> Result<Json<ApiResponse<Vec<TransactionResponse>>>, StatusCode> {
    let limit = params
        .get("limit")
        .and_then(|l| l.parse::<i64>().ok())
        .unwrap_or(100);

    match state.vault_manager.get_transactions(&owner_pubkey, Some(limit)).await {
        Ok(transactions) => {
            let response: Vec<TransactionResponse> = transactions
                .into_iter()
                .map(|t| TransactionResponse {
                    id: t.id,
                    transaction_type: t.transaction_type,
                    amount: t.amount,
                    signature: t.signature,
                    slot: t.slot,
                    block_time: t.block_time,
                    created_at: chrono::Utc::now(), // Should come from DB
                })
                .collect();

            Ok(Json(ApiResponse {
                success: true,
                data: Some(response),
                error: None,
            }))
        }
        Err(e) => Ok(Json(ApiResponse {
            success: false,
            data: None,
            error: Some(format!("Failed to get transactions: {:?}", e)),
        })),
    }
}

/// GET /vault/tvl
/// Get total value locked
async fn get_tvl(
    State(state): State<AppState>,
) -> Result<Json<ApiResponse<TVLResponse>>, StatusCode> {
    match state.balance_tracker.get_tvl().await {
        Ok(tvl) => {
            // Get additional metrics
            let metrics = state.vault_monitor.get_metrics().await
                .map_err(|_| StatusCode::INTERNAL_SERVER_ERROR)?;

            Ok(Json(ApiResponse {
                success: true,
                data: Some(TVLResponse {
                    total_value_locked: metrics.total_value_locked,
                    total_locked: metrics.total_locked,
                    total_available: metrics.total_available,
                    total_vaults: metrics.total_vaults,
                }),
                error: None,
            }))
        }
        Err(e) => Ok(Json(ApiResponse {
            success: false,
            data: None,
            error: Some(format!("Failed to get TVL: {:?}", e)),
        })),
    }
}

/// WebSocket endpoint for real-time updates
async fn websocket_handler(ws: WebSocketUpgrade) -> Response {
    // Basic WebSocket handler - can be expanded for real-time updates
    ws.on_upgrade(|socket| async move {
        // Handle WebSocket connection
        // Send real-time balance updates, deposit/withdrawal notifications, etc.
    })
}

#[tokio::main]
async fn main() -> anyhow::Result<()> {
    // Initialize tracing
    tracing_subscriber::fmt::init();

    // Load environment variables
    dotenv::dotenv().ok();

    // Configuration
    let database_url = std::env::var("DATABASE_URL")
        .expect("DATABASE_URL must be set");
    let rpc_url = std::env::var("RPC_URL")
        .unwrap_or_else(|_| "https://api.devnet.solana.com".to_string());
    let program_id = std::env::var("PROGRAM_ID")
        .unwrap_or_else(|_| "DyrTSLcBo1UkUo62ahHva8z5WrYiBxVY51SqHf13L7hV".to_string());
    let usdt_mint = std::env::var("USDT_MINT")
        .unwrap_or_else(|_| "EPjFWdd5AufqSSqeM2qN1xzybapC8G4wEGGkZwyTDt1v".to_string());

    // Database connection
    let pool = PgPool::connect(&database_url).await?;
    
    // Run migrations
    sqlx::migrate!("./migrations")
        .run(&pool)
        .await
        .unwrap_or_else(|_| {
            eprintln!("Warning: Migrations failed or not found. Continuing...");
        });

    // Initialize services
    let vault_manager = Arc::new(
        VaultManager::new(pool.clone(), rpc_url.clone(), program_id.clone())?
    );
    let balance_tracker = Arc::new(
        BalanceTracker::new(pool.clone(), rpc_url.clone(), program_id.clone())?
    );
    let cpi_manager = Arc::new(
        CPIManager::new(rpc_url.clone(), program_id.clone())?
    );
    let transaction_builder = Arc::new(
        TransactionBuilder::new(rpc_url.clone(), program_id.clone(), usdt_mint.clone())?
    );
    let vault_monitor = Arc::new(
        VaultMonitor::new(pool.clone(), rpc_url.clone(), program_id.clone(), 1000000)?
    );

    // Start vault monitoring in background
    let monitor = vault_monitor.clone();
    tokio::spawn(async move {
        monitor.start_monitoring(60).await; // Check every 60 seconds
    });

    let state = AppState {
        db: pool,
        vault_manager,
        balance_tracker,
        cpi_manager,
        transaction_builder,
        vault_monitor,
    };

    // Build router
    let app = Router::new()
        .route("/vault/initialize", post(initialize_vault))
        .route("/vault/balance/:owner_pubkey", get(get_vault_balance))
        .route("/vault/deposit", post(deposit))
        .route("/vault/withdraw", post(withdraw))
        .route("/vault/transactions/:owner_pubkey", get(get_transactions))
        .route("/vault/tvl", get(get_tvl))
        .route("/vault/ws", get(websocket_handler))
        .layer(CorsLayer::permissive())
        .with_state(state);

    // Start server
    let listener = tokio::net::TcpListener::bind("0.0.0.0:3000").await?;
    println!("Server running on http://0.0.0.0:3000");
    println!("API Endpoints:");
    println!("  POST   /vault/initialize");
    println!("  GET    /vault/balance/:owner_pubkey");
    println!("  POST   /vault/deposit");
    println!("  POST   /vault/withdraw");
    println!("  GET    /vault/transactions/:owner_pubkey");
    println!("  GET    /vault/tvl");
    println!("  WS     /vault/ws");
    
    axum::serve(listener, app).await?;

    Ok(())
}
EOF

echo "✅ Created main.rs"

echo ""
echo "🎉 Backend setup complete!"
echo ""
echo "📋 Next steps:"
echo "1. Create .env file in backend/ directory:"
echo "   DATABASE_URL=postgresql://user:password@localhost/vault_db"
echo "   RPC_URL=https://api.devnet.solana.com"
echo "   PROGRAM_ID=DyrTSLcBo1UkUo62ahHva8z5WrYiBxVY51SqHf13L7hV"
echo "   USDT_MINT=EPjFWdd5AufqSSqeM2qN1xzybapC8G4wEGGkZwyTDt1v"
echo ""
echo "2. Install dependencies:"
echo "   cd backend && cargo build"
echo ""
echo "3. Run the server:"
echo "   cd backend && cargo run"
echo ""



