//! Balance Tracker Service
//! 
//! Monitors vault balances, calculates available balance, and reconciles on-chain state

use super::error::VaultError;
use deadpool_postgres::Pool;
use solana_client::rpc_client::RpcClient;
use solana_sdk::pubkey::Pubkey;
use std::str::FromStr;
use tokio::time::{interval, Duration};

/// Balance Tracker monitors vault balances in real-time
pub struct BalanceTracker {
    db: Pool,
    rpc_client: RpcClient,
    program_id: Pubkey,
}

impl BalanceTracker {
    /// Create a new BalanceTracker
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

    /// Calculate available balance for a vault
    pub async fn calculate_available_balance(
        &self,
        owner_pubkey: &str,
    ) -> Result<i64, VaultError> {
        let client = self.db.get().await?;
        
        let row = client
            .query_opt(
                r#"
                SELECT total_balance, locked_balance
                FROM vaults
                WHERE owner_pubkey = $1
                "#,
                &[&owner_pubkey],
            )
            .await?;

        let row = row.ok_or(VaultError::VaultNotFound)?;
        let total_balance: i64 = row.get(0);
        let locked_balance: i64 = row.get(1);
        let available = total_balance - locked_balance;
        Ok(available.max(0))
    }

    /// Reconcile on-chain vs off-chain state
    pub async fn reconcile_vault(&self, owner_pubkey: &str) -> Result<(), VaultError> {
        // Fetch on-chain vault state
        let owner = Pubkey::from_str(owner_pubkey)
            .map_err(|_| VaultError::InvalidPubkey)?;
        
        let (_vault_pda, _) = Pubkey::find_program_address(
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
        let client = self.db.get().await?;
        
        let rows = client
            .query("SELECT owner_pubkey FROM vaults", &[])
            .await?;

        for row in rows {
            let owner_pubkey: String = row.get(0);
            if let Err(e) = self.reconcile_vault(&owner_pubkey).await {
                eprintln!("Error reconciling vault {}: {}", owner_pubkey, e);
            }
        }

        Ok(())
    }

    /// Alert on low balances
    pub async fn check_low_balances(&self, threshold: i64) -> Result<Vec<String>, VaultError> {
        let client = self.db.get().await?;
        
        let rows = client
            .query(
                r#"
                SELECT owner_pubkey
                FROM vaults
                WHERE (total_balance - locked_balance) < $1
                "#,
                &[&threshold],
            )
            .await?;

        Ok(rows.into_iter().map(|row| row.get::<_, String>(0)).collect())
    }

    /// Get total value locked (TVL)
    pub async fn get_tvl(&self) -> Result<i64, VaultError> {
        let client = self.db.get().await?;
        
        let row = client
            .query_one(
                "SELECT COALESCE(SUM(total_balance), 0)::BIGINT as tvl FROM vaults",
                &[],
            )
            .await?;

        Ok(row.get::<_, i64>(0))
    }
}
