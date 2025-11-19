use thiserror::Error;

#[derive(Error, Debug)]
pub enum VaultError {
    #[error("Database error: {0}")]
    Database(#[from] tokio_postgres::Error),
    
    #[error("Pool error: {0}")]
    Pool(#[from] deadpool_postgres::PoolError),
    
    #[error("Invalid pubkey format")]
    InvalidPubkey,
    
    #[error("Insufficient balance")]
    InsufficientBalance,
    
    #[error("Vault not found")]
    VaultNotFound,
    
    #[error("Unknown error: {0}")]
    Unknown(String),
}

