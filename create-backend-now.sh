#!/bin/bash
# Quick backend file creation - run this on Linux
# Copy and paste this entire script into your terminal

cd ~/solana-projects/collateral_vault
mkdir -p backend/src backend/migrations

# Update Cargo.toml with binary target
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

[[bin]]
name = "vault-backend"
path = "src/main.rs"
EOF

echo "✅ Cargo.toml created"

# Since the files are large, I'll provide a simpler approach:
# Copy from Windows location if accessible, or use the files that should exist
echo ""
echo "📋 Files needed in backend/src/:"
echo "  - lib.rs"
echo "  - error.rs"
echo "  - types.rs"
echo "  - vault_manager.rs"
echo "  - balance_tracker.rs"
echo "  - cpi_manager.rs"
echo "  - transaction_builder.rs"
echo "  - vault_monitor.rs"
echo "  - main.rs"
echo ""
echo "These files exist on Windows. You can:"
echo "1. Copy them via WSL: cp -r /mnt/c/Users/91934/OneDrive/Desktop/solana-projects/collateral_vault/backend/src/* ~/solana-projects/collateral_vault/backend/src/"
echo "2. Or I can create a script with all file contents (very long)"



