use serde::{Deserialize, Serialize};
use tokio_postgres::Row;

/// Vault balance information
#[derive(Debug, Serialize, Deserialize, Clone)]
pub struct VaultBalance {
    pub owner_pubkey: String,
    pub vault_pubkey: String,
    pub total_balance: i64,
    pub locked_balance: i64,
    pub available_balance: i64,
    pub total_deposited: i64,
    pub total_withdrawn: i64,
}

impl From<Row> for VaultBalance {
    fn from(row: Row) -> Self {
        Self {
            owner_pubkey: row.get("owner_pubkey"),
            vault_pubkey: row.get("vault_pubkey"),
            total_balance: row.get("total_balance"),
            locked_balance: row.get("locked_balance"),
            available_balance: row.get::<_, i64>("available_balance"),
            total_deposited: row.get("total_deposited"),
            total_withdrawn: row.get("total_withdrawn"),
        }
    }
}

/// Transaction record
#[derive(Debug, Serialize, Deserialize)]
pub struct Transaction {
    pub id: i64,
    pub vault_id: i64,
    pub transaction_type: String,
    pub amount: i64,
    pub signature: String,
    pub slot: Option<i64>,
    pub block_time: Option<chrono::DateTime<chrono::Utc>>,
}

impl From<Row> for Transaction {
    fn from(row: Row) -> Self {
        // Handle block_time conversion from PostgreSQL timestamp
        // Convert from SystemTime to chrono::DateTime<Utc>
        let block_time: Option<std::time::SystemTime> = row.try_get("block_time").ok();
        let block_time = block_time.map(|st| {
            let dur = st.duration_since(std::time::UNIX_EPOCH).unwrap_or_default();
            chrono::DateTime::from_timestamp(dur.as_secs() as i64, dur.subsec_nanos())
                .unwrap_or_else(chrono::Utc::now)
        });
        
        Self {
            id: row.get("id"),
            vault_id: row.get("vault_id"),
            transaction_type: row.get("transaction_type"),
            amount: row.get("amount"),
            signature: row.get("signature"),
            slot: row.get("slot"),
            block_time,
        }
    }
}

