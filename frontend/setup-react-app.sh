#!/bin/bash
# Setup React app properly

cd ~/solana-projects/collateral_vault/frontend || exit 1

echo "🔧 Setting up React app..."

# 1. Create proper index.html for React
echo "📄 Creating index.html for React..."
cat > index.html << 'EOF'
<!DOCTYPE html>
<html lang="en">
  <head>
    <meta charset="UTF-8" />
    <link rel="icon" type="image/svg+xml" href="/vite.svg" />
    <meta name="viewport" content="width=device-width, initial-scale=1.0" />
    <title>Collateral Vault</title>
  </head>
  <body>
    <div id="root"></div>
    <script type="module" src="/src/main.tsx"></script>
  </body>
</html>
EOF

# 2. Ensure IDL file exists (create minimal if missing)
echo "📋 Checking IDL file..."
mkdir -p src/idl
if [ ! -f src/idl/collateral_vault.json ]; then
  if [ -f ../../target/idl/collateral_vault.json ]; then
    echo "   Copying IDL from target..."
    cp ../../target/idl/collateral_vault.json src/idl/collateral_vault.json
  else
    echo "   ⚠️  Creating minimal IDL placeholder..."
    cat > src/idl/collateral_vault.json << 'IDLEOF'
{
  "version": "0.1.0",
  "name": "collateral_vault",
  "instructions": [],
  "accounts": [
    {
      "name": "CollateralVault",
      "type": {
        "kind": "struct",
        "fields": [
          {"name": "owner", "type": "publicKey"},
          {"name": "totalBalance", "type": "u64"},
          {"name": "lockedBalance", "type": "u64"}
        ]
      }
    }
  ],
  "types": []
}
IDLEOF
  fi
fi

# 3. Ensure .env exists
if [ ! -f .env ]; then
  echo "🔐 Creating .env file..."
  cat > .env << 'ENVEOF'
VITE_API_URL=http://localhost:3000
VITE_RPC_URL=https://api.devnet.solana.com
VITE_PROGRAM_ID=DyrTSLcBo1UkUo62ahHva8z5WrYiBxVY51SqHf13L7hV
VITE_USDT_MINT=EPjFWdd5AufqSSqeM2qN1xzybapC8G4wEGGkZwyTDt1v
ENVEOF
fi

# 4. Check if all source files exist
echo "📁 Checking source files..."
required_files=(
  "src/main.tsx"
  "src/App.tsx"
  "src/solana.ts"
  "src/components/WalletButton.tsx"
  "src/components/VaultPanel.tsx"
  "vite.config.ts"
)

missing_files=()
for file in "${required_files[@]}"; do
  if [ ! -f "$file" ]; then
    missing_files+=("$file")
  fi
done

if [ ${#missing_files[@]} -gt 0 ]; then
  echo "   ❌ Missing files:"
  for file in "${missing_files[@]}"; do
    echo "      - $file"
  done
  echo "   ⚠️  Some source files are missing. The app may not work correctly."
else
  echo "   ✅ All required files exist"
fi

echo ""
echo "✅ Setup complete!"
echo ""
echo "📋 Next steps:"
echo "   1. Stop the current dev server (Ctrl+C)"
echo "   2. Run: npm run dev"
echo "   3. Open: http://localhost:5174 (or the port shown)"
echo "   4. Check the terminal for any compilation errors"
echo ""



