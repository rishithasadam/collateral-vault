use axum::{
    extract::{Path, Query, State, WebSocketUpgrade, ws::{Message, WebSocket}},
    http::StatusCode,
    response::{Json, Response},
    routing::{get, post},
    Router,
};
use futures_util::{SinkExt, StreamExt};
use chrono::{DateTime, Utc};
use serde::{Deserialize, Serialize};
use deadpool_postgres::{Pool, Config};
use tokio_postgres::{NoTls, Config as PgConfig};
use std::sync::Arc;
use tower_http::cors::CorsLayer;
// Use the library modules
use vault_backend::*;

/// Application state containing database connection pool and services
#[derive(Clone)]
struct AppState {
    db: Pool,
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

#[derive(Debug, Deserialize)]
struct LockRequest {
    owner_pubkey: String,
    amount: i64,
}

#[derive(Debug, Deserialize)]
struct UnlockRequest {
    owner_pubkey: String,
    amount: i64,
}

#[derive(Debug, Deserialize)]
struct TransferRequest {
    from_pubkey: String,
    to_pubkey: String,
    amount: i64,
    signature: String,
    slot: Option<i64>,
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
        Ok(_balance) => {
            // Get full vault info with timestamps
            let client = state.db.get().await
                .map_err(|_| StatusCode::INTERNAL_SERVER_ERROR)?;
            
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
                        total_withdrawn,
                        created_at,
                        updated_at
                    FROM vaults
                    WHERE owner_pubkey = $1
                    "#,
                    &[&owner_pubkey],
                )
                .await
                .map_err(|_| StatusCode::INTERNAL_SERVER_ERROR)?;

            match row {
                Some(row) => {
                    let balance = VaultBalance {
                        owner_pubkey: row.get(0),
                        vault_pubkey: row.get(1),
                        total_balance: row.get(2),
                        locked_balance: row.get(3),
                        available_balance: row.get(4),
                        total_deposited: row.get(5),
                        total_withdrawn: row.get(6),
                        created_at: row.get(7),
                        updated_at: row.get(8),
                    };
                    Ok(Json(ApiResponse {
                        success: true,
                        data: Some(balance),
                        error: None,
                    }))
                }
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

/// POST /vault/lock
/// Lock collateral
async fn lock_collateral(
    State(state): State<AppState>,
    Json(req): Json<LockRequest>,
) -> Result<Json<ApiResponse<String>>, StatusCode> {
    eprintln!("🔒 Lock request received: owner={}, amount={}", req.owner_pubkey, req.amount);
    
    if req.owner_pubkey.len() != 44 || req.amount <= 0 {
        eprintln!("❌ Invalid request: owner_pubkey len={}, amount={}", req.owner_pubkey.len(), req.amount);
        return Ok(Json(ApiResponse {
            success: false,
            data: None,
            error: Some("Invalid owner_pubkey or amount".to_string()),
        }));
    }

    match state.vault_manager.lock_collateral(&req.owner_pubkey, req.amount).await {
        Ok(_) => {
            eprintln!("✅ Lock successful");
            Ok(Json(ApiResponse {
                success: true,
                data: Some(format!("Locked {} USDT", req.amount as f64 / 1e6)),
                error: None,
            }))
        },
        Err(e) => {
            eprintln!("❌ Lock failed: {:?}", e);
            Ok(Json(ApiResponse {
                success: false,
                data: None,
                error: Some(format!("Failed to lock collateral: {:?}", e)),
            }))
        },
    }
}

/// POST /vault/unlock
/// Unlock collateral
async fn unlock_collateral(
    State(state): State<AppState>,
    Json(req): Json<UnlockRequest>,
) -> Result<Json<ApiResponse<String>>, StatusCode> {
    if req.owner_pubkey.len() != 44 || req.amount <= 0 {
        return Ok(Json(ApiResponse {
            success: false,
            data: None,
            error: Some("Invalid owner_pubkey or amount".to_string()),
        }));
    }

    match state.vault_manager.unlock_collateral(&req.owner_pubkey, req.amount).await {
        Ok(_) => Ok(Json(ApiResponse {
            success: true,
            data: Some(format!("Unlocked {} USDT", req.amount as f64 / 1e6)),
            error: None,
        })),
        Err(e) => Ok(Json(ApiResponse {
            success: false,
            data: None,
            error: Some(format!("Failed to unlock collateral: {:?}", e)),
        })),
    }
}

/// POST /vault/transfer
/// Transfer collateral between vaults
async fn transfer_collateral(
    State(state): State<AppState>,
    Json(req): Json<TransferRequest>,
) -> Result<Json<ApiResponse<String>>, StatusCode> {
    if req.from_pubkey.len() != 44 || req.to_pubkey.len() != 44 || req.amount <= 0 {
        return Ok(Json(ApiResponse {
            success: false,
            data: None,
            error: Some("Invalid pubkeys or amount".to_string()),
        }));
    }

    match state.vault_manager
        .transfer_collateral(
            &req.from_pubkey,
            &req.to_pubkey,
            req.amount,
            &req.signature,
            req.slot,
        )
        .await
    {
        Ok(_) => Ok(Json(ApiResponse {
            success: true,
            data: Some(format!("Transferred {} USDT successfully", req.amount as f64 / 1e6)),
            error: None,
        })),
        Err(e) => Ok(Json(ApiResponse {
            success: false,
            data: None,
            error: Some(format!("Failed to transfer: {:?}", e)),
        })),
    }
}

/// GET /vault/tvl
/// Get total value locked
async fn get_tvl(
    State(state): State<AppState>,
) -> Result<Json<ApiResponse<TVLResponse>>, StatusCode> {
    match state.balance_tracker.get_tvl().await {
        Ok(_tvl) => {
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
async fn websocket_handler(
    ws: WebSocketUpgrade,
    State(state): State<AppState>,
) -> Response {
    ws.on_upgrade(|socket| async move {
        let (mut sender, mut receiver) = socket.split();
        
        // Handle incoming messages
        let mut rx_task = tokio::spawn(async move {
            while let Some(Ok(msg)) = receiver.next().await {
                if let Message::Text(text) = msg {
                    // Parse subscription request
                    if let Ok(data) = serde_json::from_str::<serde_json::Value>(&text) {
                        if let Some(msg_type) = data.get("type").and_then(|v| v.as_str()) {
                            if msg_type == "subscribe" {
                                // Client subscribed to updates
                                // In production, you'd track subscriptions per wallet
                                println!("Client subscribed to updates");
                            }
                        }
                    }
                }
            }
        });
        
        // Send periodic updates
        let state_clone = state.clone();
        let mut tx_task = tokio::spawn(async move {
            let mut interval = tokio::time::interval(tokio::time::Duration::from_secs(5));
            
            loop {
                interval.tick().await;
                
                // Get TVL updates
                if let Ok(_tvl) = state_clone.balance_tracker.get_tvl().await {
                    let metrics = match state_clone.vault_monitor.get_metrics().await {
                        Ok(m) => m,
                        Err(_) => continue, // Skip this update if metrics fail
                    };
                    
                    let update = serde_json::json!({
                        "type": "tvl_update",
                        "data": {
                            "total_value_locked": metrics.total_value_locked,
                            "total_locked": metrics.total_locked,
                            "total_available": metrics.total_available,
                            "total_vaults": metrics.total_vaults,
                        }
                    });
                    
                    if sender.send(Message::Text(update.to_string())).await.is_err() {
                        break;
                    }
                }
            }
        });
        
        // Wait for either task to complete
        tokio::select! {
            _ = rx_task => {},
            _ = tx_task => {},
        }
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
    // Allow password to be set separately via environment variable
    let db_password = std::env::var("DB_PASSWORD")
        .unwrap_or_else(|_| String::new());
    let rpc_url = std::env::var("RPC_URL")
        .unwrap_or_else(|_| "https://api.devnet.solana.com".to_string());
    let program_id = std::env::var("PROGRAM_ID")
        .unwrap_or_else(|_| "DyrTSLcBo1UkUo62ahHva8z5WrYiBxVY51SqHf13L7hV".to_string());
    let usdt_mint = std::env::var("USDT_MINT")
        .unwrap_or_else(|_| "EPjFWdd5AufqSSqeM2qN1xzybapC8G4wEGGkZwyTDt1v".to_string());

    // Database connection
    // Parse connection string manually to avoid URL encoding issues
    let mut config = Config::new();
    
    // Try to parse the URL, but if it fails, use manual config
    if let Ok(pg_config) = database_url.parse::<PgConfig>() {
        // Successfully parsed, extract values
        if let Some(user) = pg_config.get_user() {
            config.user = Some(user.to_string());
        }
        // Use password from environment variable if set, otherwise from URL
        if !db_password.is_empty() {
            eprintln!("🔐 Using password from DB_PASSWORD env var");
            config.password = Some(db_password);
        } else if let Some(password) = pg_config.get_password() {
            let pwd_str = String::from_utf8_lossy(password).to_string();
            eprintln!("🔐 Password from URL: '{}' (length: {})", 
                pwd_str.replace("@", "[AT]"), pwd_str.len());
            config.password = Some(pwd_str);
        } else {
            config.password = Some(String::new());
        }
        if let Some(host) = pg_config.get_hosts().first() {
            if let tokio_postgres::config::Host::Tcp(hostname) = host {
                config.host = Some(hostname.clone());
            }
        }
        if let Some(port) = pg_config.get_ports().first() {
            config.port = Some(*port);
        }
        if let Some(dbname) = pg_config.get_dbname() {
            config.dbname = Some(dbname.to_string());
        }
    } else {
        // Fallback: manual config (for peer auth or simple cases)
        eprintln!("⚠️  Could not parse URL, using manual config");
        config.user = Some("user".to_string());
        config.host = Some("localhost".to_string());
        config.port = Some(5432);
        config.dbname = Some("vault_db".to_string());
        // Try to extract password from URL manually
        // Format: postgresql://user:password@host/db
        if let Some(auth_part) = database_url.split('@').next() {
            if let Some(creds) = auth_part.strip_prefix("postgresql://") {
                if let Some((user_part, rest)) = creds.split_once(':') {
                    // rest might contain password or just host
                    if rest.contains('@') {
                        // Has password
                        let pwd = rest.split('@').next().unwrap_or("");
                        let decoded = urlencoding::decode(pwd).unwrap_or_else(|_| pwd.into());
                        eprintln!("🔐 Manual password: '{}'", decoded.replace("@", "[AT]"));
                        config.password = Some(decoded.to_string());
                    } else {
                        config.password = Some(String::new());
                    }
                }
            }
        }
        if config.password.is_none() {
            config.password = Some(String::new());
        }
    }
    
    // Set connection pool size
    config.pool = Some(deadpool_postgres::PoolConfig::new(10));
    
    let pool = config.create_pool(None, NoTls)
        .map_err(|e| anyhow::anyhow!("Failed to create connection pool: {}", e))?;
    
    // Test the connection with detailed error
    match pool.get().await {
        Ok(test_client) => {
            match test_client.query_one("SELECT 1 as test", &[]).await {
                Ok(_) => eprintln!("✅ Database connection successful!"),
                Err(e) => {
                    eprintln!("❌ Database query failed: {:?}", e);
                    return Err(anyhow::anyhow!("Database query failed: {}", e));
                }
            }
        }
        Err(e) => {
            eprintln!("❌ Failed to get database connection: {:?}", e);
            eprintln!("Connection URL: {}", database_url);
            return Err(anyhow::anyhow!("Failed to get database connection: {}", e));
        }
    }
    
    // Note: Migrations should be run separately using psql or a migration tool
    eprintln!("Note: Ensure database schema is applied. Run: psql vault_db < database/schema.sql");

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

    // 404 handler
    async fn handle_404() -> Result<Json<ApiResponse<String>>, StatusCode> {
        Ok(Json(ApiResponse {
            success: false,
            data: None,
            error: Some("Endpoint not found. Available endpoints: /vault/initialize, /vault/balance/:owner_pubkey, /vault/deposit, /vault/withdraw, /vault/lock, /vault/unlock, /vault/transfer, /vault/transactions/:owner_pubkey, /vault/tvl, /vault/ws".to_string()),
        }))
    }

    // Build router
    let app = Router::new()
        .route("/vault/initialize", post(initialize_vault))
        .route("/vault/balance/:owner_pubkey", get(get_vault_balance))
        .route("/vault/deposit", post(deposit))
        .route("/vault/withdraw", post(withdraw))
        .route("/vault/lock", post(lock_collateral))
        .route("/vault/unlock", post(unlock_collateral))
        .route("/vault/transfer", post(transfer_collateral))
        .route("/vault/transactions/:owner_pubkey", get(get_transactions))
        .route("/vault/tvl", get(get_tvl))
        .route("/vault/ws", get(websocket_handler))
        .fallback(handle_404)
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
    println!("  POST   /vault/lock");
    println!("  POST   /vault/unlock");
    println!("  POST   /vault/transfer");
    println!("  GET    /vault/transactions/:owner_pubkey");
    println!("  GET    /vault/tvl");
    println!("  WS     /vault/ws");
    
    axum::serve(listener, app).await?;

    Ok(())
}
