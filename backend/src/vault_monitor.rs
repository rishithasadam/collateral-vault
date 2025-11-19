//! Vault Monitor Service
//! 
//! Continuously monitors vaults for security and analytics

use super::error::VaultError;
use deadpool_postgres::Pool;
use solana_client::rpc_client::RpcClient;
use solana_sdk::pubkey::Pubkey;
use std::str::FromStr;
use tokio::time::{interval, Duration};
use std::collections::HashMap;

/// Vault Monitor continuously monitors all vaults
pub struct VaultMonitor {
    db: Pool,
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
        db: Pool,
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
                eprintln!("Error in monitor cycle: {:?}", e);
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
        let client = self.db.get().await
            .map_err(|e| VaultError::Pool(e))?;
        
        let row = client
            .query_one(
                r#"
                SELECT COUNT(*) as count
                FROM transactions
                WHERE created_at > NOW() - INTERVAL '1 hour'
                AND signature LIKE 'failed%'
                "#,
                &[],
            )
            .await?;

        let count: i64 = row.get(0);
        if count > 100 {
            eprintln!("⚠️  WARNING: High number of failed transactions detected!");
        }

        Ok(())
    }

    /// Check for unusual activity
    async fn check_unusual_activity(&self) -> Result<(), VaultError> {
        let client = self.db.get().await
            .map_err(|e| VaultError::Pool(e))?;
        
        let rows = client
            .query(
                r#"
                SELECT owner_pubkey, amount
                FROM transactions t
                JOIN vaults v ON t.vault_id = v.id
                WHERE t.transaction_type = 'withdraw'
                AND t.amount > 1000000000
                AND t.created_at > NOW() - INTERVAL '1 hour'
                "#,
                &[],
            )
            .await?;

        for row in rows {
            let owner_pubkey: String = row.get(0);
            let amount: i64 = row.get(1);
            println!("⚠️  Large withdrawal detected: {} USDT from {}", 
                amount as f64 / 1_000_000.0,
                owner_pubkey);
        }

        Ok(())
    }

    /// Get total value locked
    pub async fn get_tvl(&self) -> Result<i64, VaultError> {
        let client = self.db.get().await
            .map_err(|e| VaultError::Pool(e))?;
        
        let row = client
            .query_one(
                "SELECT COALESCE(SUM(total_balance), 0)::BIGINT as tvl FROM vaults",
                &[],
            )
            .await?;

        Ok(row.get::<_, i64>(0))
    }

    /// Get vault metrics
    pub async fn get_metrics(&self) -> Result<VaultMetrics, VaultError> {
        let client = self.db.get().await
            .map_err(|e| VaultError::Pool(e))?;
        
        let row = client
            .query_one(
                r#"
                SELECT 
                    COUNT(*)::BIGINT as total_vaults,
                    COALESCE(SUM(total_balance), 0)::BIGINT as total_value_locked,
                    COALESCE(SUM(locked_balance), 0)::BIGINT as total_locked,
                    COALESCE(SUM(total_balance - locked_balance), 0)::BIGINT as total_available,
                    COALESCE(AVG(total_balance), 0)::DOUBLE PRECISION as average_balance
                FROM vaults
                "#,
                &[],
            )
            .await?;

        Ok(VaultMetrics {
            total_vaults: row.get::<_, i64>(0),
            total_value_locked: row.get::<_, i64>(1),
            total_locked: row.get::<_, i64>(2),
            total_available: row.get::<_, i64>(3),
            average_balance: row.get::<_, f64>(4),
        })
    }

    /// Track deposit/withdrawal flows
    pub async fn get_flow_metrics(&self, hours: i64) -> Result<HashMap<String, i64>, VaultError> {
        let client = self.db.get().await
            .map_err(|e| VaultError::Pool(e))?;
        
        let rows = client
            .query(
                r#"
                SELECT 
                    transaction_type,
                    COALESCE(SUM(amount), 0)::BIGINT as total
                FROM transactions
                WHERE created_at > NOW() - INTERVAL '1 hour' * $1
                GROUP BY transaction_type
                "#,
                &[&hours],
            )
            .await?;

        let mut result = HashMap::new();
        for row in rows {
            let transaction_type: String = row.get::<_, String>(0);
            let total: i64 = row.get::<_, i64>(1);
            result.insert(transaction_type, total);
        }

        Ok(result)
    }
}
