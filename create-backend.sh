#!/bin/bash
# Create complete backend structure

set -e

cd ~/solana-projects/collateral_vault

echo "🔧 Creating backend structure..."

# Create directories
mkdir -p backend/src
mkdir -p backend/migrations

echo "✅ Created directories"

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

# Note: The source files are too large to create via script
# I'll provide instructions to copy them or create a simpler version

echo ""
echo "⚠️  Backend structure created, but source files need to be added."
echo ""
echo "Next steps:"
echo "1. Copy backend/src/*.rs files from Windows to Linux"
echo "2. Or I can create a simplified version to get you started"
echo ""
echo "Would you like me to create a simplified backend to get started?"




