#!/bin/bash
# Complete backend creation script - creates all files
# Run this on your Linux system

set -e

cd ~/solana-projects/collateral_vault

echo "🔧 Creating complete backend structure with all files..."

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
cat > backend/src/lib.rs << 'LIBEOF'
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
LIBEOF

echo "✅ Created lib.rs"

# Create error.rs
cat > backend/src/error.rs << 'ERROREOF'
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
ERROREOF

echo "✅ Created error.rs"

# Create types.rs
cat > backend/src/types.rs << 'TYPESEOF'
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
TYPESEOF

echo "✅ Created types.rs"

# Note: The remaining files (vault_manager, balance_tracker, etc.) are very large
# I'll create them in a separate step or provide a download script

echo ""
echo "✅ Basic files created!"
echo ""
echo "📋 Remaining files to create:"
echo "  - vault_manager.rs"
echo "  - balance_tracker.rs"
echo "  - cpi_manager.rs"
echo "  - transaction_builder.rs"
echo "  - vault_monitor.rs"
echo "  - main.rs"
echo ""
echo "These files are large. Creating them now..."

# Continue with remaining files in next part...




