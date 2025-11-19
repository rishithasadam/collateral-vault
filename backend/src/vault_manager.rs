//! Vault Manager Service
//! 
//! Manages vault lifecycle, deposits, withdrawals, and state queries

use super::types::{VaultBalance, Transaction};
use super::error::VaultError;
use deadpool_postgres::Pool;
use solana_client::rpc_client::RpcClient;
use solana_sdk::pubkey::Pubkey;
use std::str::FromStr;

/// Vault Manager handles all vault operations
pub struct VaultManager {
    db: Pool,
    rpc_client: RpcClient,
    program_id: Pubkey,
}

impl VaultManager {
    /// Create a new VaultManager
    pub fn new(db: Pool, rpc_url: String, program_id: String) -> Result<Self, VaultError> {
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

        // Derive vault ATA PDA
        let (vault_ata_pda, _) = Pubkey::find_program_address(
            &[b"vault-ata", vault_pda.as_ref()],
            &self.program_id,
        );

        let client = self.db.get().await?;

        // Check if vault already exists in database
        let existing = client
            .query_opt(
                "SELECT id FROM vaults WHERE owner_pubkey = $1",
                &[&owner_pubkey],
            )
            .await?;

        if existing.is_some() {
            return Err(VaultError::VaultNotFound); // Vault already exists
        }

        // Create vault record in database
        client
            .execute(
                r#"
                INSERT INTO vaults (owner_pubkey, vault_pubkey, vault_ata_pubkey, usdt_mint_pubkey, total_balance, locked_balance, total_deposited, total_withdrawn)
                VALUES ($1, $2, $3, $4, 0, 0, 0, 0)
                "#,
                &[
                    &owner_pubkey,
                    &vault_pda.to_string(),
                    &vault_ata_pda.to_string(), // Properly derived ATA PDA
                    &"EPjFWdd5AufqSSqeM2qN1xzybapC8G4wEGGkZwyTDt1v", // USDT mint
                ],
            )
            .await?;

        Ok(vault_pda.to_string())
    }

    /// Get vault balance for a user
    pub async fn get_vault_balance(&self, owner_pubkey: &str) -> Result<VaultBalance, VaultError> {
        let client = self.db.get().await?;

        let row = client
            .query_opt(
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
                &[&owner_pubkey],
            )
            .await?;

        match row {
            Some(row) => Ok(VaultBalance::from(row)),
            None => Err(VaultError::VaultNotFound),
        }
    }

    /// Record a deposit transaction
    pub async fn record_deposit(
        &self,
        owner_pubkey: &str,
        amount: i64,
        signature: &str,
        slot: Option<i64>,
    ) -> Result<(), VaultError> {
        let mut client = self.db.get().await?;
        let transaction = client.transaction().await?;

        // Get or create vault
        let vault_id: i64 = transaction
            .query_one(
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
                &[
                    &owner_pubkey,
                    &"", // vault_pubkey
                    &"", // vault_ata_pubkey
                    &"EPjFWdd5AufqSSqeM2qN1xzybapC8G4wEGGkZwyTDt1v",
                    &amount,
                ],
            )
            .await?
            .get(0);

        // Record transaction
        transaction
            .execute(
                r#"
                INSERT INTO transactions (vault_id, transaction_type, amount, signature, slot)
                VALUES ($1, 'deposit', $2, $3, $4)
                "#,
                &[&vault_id, &amount, &signature, &slot],
            )
            .await?;

        transaction.commit().await?;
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
        let mut client = self.db.get().await?;
        let transaction = client.transaction().await?;

        // Check available balance
        let vault_row = transaction
            .query_opt(
                r#"
                SELECT id, total_balance, locked_balance, (total_balance - locked_balance) as available_balance
                FROM vaults
                WHERE owner_pubkey = $1
                FOR UPDATE
                "#,
                &[&owner_pubkey],
            )
            .await?;

        let vault_row = vault_row.ok_or(VaultError::VaultNotFound)?;
        let vault_id: i64 = vault_row.get(0);
        let total_balance: i64 = vault_row.get(1);
        let locked_balance: i64 = vault_row.get(2);
        let available = total_balance - locked_balance;
        
        if available < amount {
            return Err(VaultError::InsufficientBalance);
        }

        // Update vault
        transaction
            .execute(
                r#"
                UPDATE vaults
                SET 
                    total_balance = total_balance - $1,
                    total_withdrawn = total_withdrawn + $1,
                    updated_at = NOW()
                WHERE id = $2
                "#,
                &[&amount, &vault_id],
            )
            .await?;

        // Record transaction
        transaction
            .execute(
                r#"
                INSERT INTO transactions (vault_id, transaction_type, amount, signature, slot)
                VALUES ($1, 'withdraw', $2, $3, $4)
                "#,
                &[&vault_id, &amount, &signature, &slot],
            )
            .await?;

        transaction.commit().await?;
        Ok(())
    }

    /// Lock collateral (increase locked_balance)
    pub async fn lock_collateral(
        &self,
        owner_pubkey: &str,
        amount: i64,
    ) -> Result<(), VaultError> {
        let mut client = self.db.get().await?;
        let transaction = client.transaction().await?;

        // Check available balance
        let vault_row = transaction
            .query_opt(
                r#"
                SELECT id, total_balance, locked_balance, (total_balance - locked_balance) as available_balance
                FROM vaults
                WHERE owner_pubkey = $1
                FOR UPDATE
                "#,
                &[&owner_pubkey],
            )
            .await?;

        let vault_row = vault_row.ok_or(VaultError::VaultNotFound)?;
        let vault_id: i64 = vault_row.get(0);
        let total_balance: i64 = vault_row.get(1);
        let locked_balance: i64 = vault_row.get(2);
        let available = total_balance - locked_balance;
        
        if available < amount {
            return Err(VaultError::InsufficientBalance);
        }

        // Update locked balance
        transaction
            .execute(
                r#"
                UPDATE vaults
                SET 
                    locked_balance = locked_balance + $1,
                    updated_at = NOW()
                WHERE id = $2
                "#,
                &[&amount, &vault_id],
            )
            .await?;

        transaction.commit().await?;
        Ok(())
    }

    /// Unlock collateral (decrease locked_balance)
    pub async fn unlock_collateral(
        &self,
        owner_pubkey: &str,
        amount: i64,
    ) -> Result<(), VaultError> {
        let mut client = self.db.get().await?;
        let transaction = client.transaction().await?;

        // Check locked balance
        let vault_row = transaction
            .query_opt(
                r#"
                SELECT id, locked_balance
                FROM vaults
                WHERE owner_pubkey = $1
                FOR UPDATE
                "#,
                &[&owner_pubkey],
            )
            .await?;

        let vault_row = vault_row.ok_or(VaultError::VaultNotFound)?;
        let vault_id: i64 = vault_row.get(0);
        let locked_balance: i64 = vault_row.get(1);
        
        if locked_balance < amount {
            return Err(VaultError::InsufficientBalance);
        }

        // Update locked balance
        transaction
            .execute(
                r#"
                UPDATE vaults
                SET 
                    locked_balance = locked_balance - $1,
                    updated_at = NOW()
                WHERE id = $2
                "#,
                &[&amount, &vault_id],
            )
            .await?;

        transaction.commit().await?;
        Ok(())
    }

    /// Get transaction history for a user
    pub async fn get_transactions(
        &self,
        owner_pubkey: &str,
        limit: Option<i64>,
    ) -> Result<Vec<crate::types::Transaction>, VaultError> {
        let limit = limit.unwrap_or(100);
        let client = self.db.get().await?;
        
        let rows = client
            .query(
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
                &[&owner_pubkey, &limit],
            )
            .await?;

        Ok(rows.into_iter().map(Transaction::from).collect())
    }

    /// Transfer collateral between vaults
    pub async fn transfer_collateral(
        &self,
        from_pubkey: &str,
        to_pubkey: &str,
        amount: i64,
        signature: &str,
        slot: Option<i64>,
    ) -> Result<(), VaultError> {
        let mut client = self.db.get().await?;
        let transaction = client.transaction().await?;

        // Check from vault available balance
        let from_row = transaction
            .query_opt(
                r#"
                SELECT id, total_balance, locked_balance, (total_balance - locked_balance) as available_balance
                FROM vaults
                WHERE owner_pubkey = $1
                FOR UPDATE
                "#,
                &[&from_pubkey],
            )
            .await?;

        let from_row = from_row.ok_or(VaultError::VaultNotFound)?;
        let from_vault_id: i64 = from_row.get(0);
        let from_total: i64 = from_row.get(1);
        let from_locked: i64 = from_row.get(2);
        let from_available = from_total - from_locked;
        
        if from_available < amount {
            return Err(VaultError::InsufficientBalance);
        }

        // Derive vault PDA for recipient
        let to_owner = Pubkey::from_str(to_pubkey)
            .map_err(|_| VaultError::InvalidPubkey)?;
        
        let (to_vault_pda, _) = Pubkey::find_program_address(
            &[b"vault", to_owner.as_ref()],
            &self.program_id,
        );

        // Derive vault ATA PDA for recipient
        let (to_vault_ata_pda, _) = Pubkey::find_program_address(
            &[b"vault-ata", to_vault_pda.as_ref()],
            &self.program_id,
        );

        // Get or create to vault
        let to_vault_id: i64 = transaction
            .query_one(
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
                &[
                    &to_pubkey,
                    &to_vault_pda.to_string(), // Properly derived vault PDA
                    &to_vault_ata_pda.to_string(), // Properly derived ATA PDA
                    &"EPjFWdd5AufqSSqeM2qN1xzybapC8G4wEGGkZwyTDt1v",
                    &amount,
                ],
            )
            .await?
            .get(0);

        // Debit from vault
        transaction
            .execute(
                r#"
                UPDATE vaults
                SET 
                    total_balance = total_balance - $1,
                    total_withdrawn = total_withdrawn + $1,
                    updated_at = NOW()
                WHERE id = $2
                "#,
                &[&amount, &from_vault_id],
            )
            .await?;

        // Credit to vault
        transaction
            .execute(
                r#"
                UPDATE vaults
                SET 
                    total_balance = total_balance + $1,
                    total_deposited = total_deposited + $1,
                    updated_at = NOW()
                WHERE id = $2
                "#,
                &[&amount, &to_vault_id],
            )
            .await?;

        // Record transfer transaction for sender (append _out to make signature unique)
        let sender_signature = format!("{}_out", signature);
        transaction
            .execute(
                r#"
                INSERT INTO transactions (vault_id, transaction_type, amount, signature, slot)
                VALUES ($1, 'transfer_out', $2, $3, $4)
                "#,
                &[&from_vault_id, &amount, &sender_signature, &slot],
            )
            .await?;

        // Record transfer transaction for receiver (append _in to make signature unique)
        let receiver_signature = format!("{}_in", signature);
        transaction
            .execute(
                r#"
                INSERT INTO transactions (vault_id, transaction_type, amount, signature, slot)
                VALUES ($1, 'transfer_in', $2, $3, $4)
                "#,
                &[&to_vault_id, &amount, &receiver_signature, &slot],
            )
            .await?;

        transaction.commit().await?;
        Ok(())
    }
}
