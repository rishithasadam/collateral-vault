#!/bin/bash
# Generate all backend source files

set -e

cd ~/solana-projects/collateral_vault

echo "🔧 Generating complete backend structure..."

# Create directories
mkdir -p backend/src
mkdir -p backend/migrations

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

# Note: The source files are very large. 
# I'll create a Python script that can generate them, or provide instructions
# to copy from Windows, or create a simplified version.

echo ""
echo "📋 Backend structure created!"
echo ""
echo "Next: You need to add the .rs source files."
echo ""
echo "Options:"
echo "1. Copy from Windows: backend/src/*.rs"
echo "2. I can create a simplified working version"
echo "3. Use git to sync (if using version control)"
echo ""
echo "The files needed are:"
echo "  - backend/src/main.rs"
echo "  - backend/src/lib.rs"
echo "  - backend/src/types.rs"
echo "  - backend/src/error.rs"
echo "  - backend/src/vault_manager.rs"
echo "  - backend/src/balance_tracker.rs"
echo "  - backend/src/cpi_manager.rs"
echo "  - backend/src/transaction_builder.rs"
echo "  - backend/src/vault_monitor.rs"




