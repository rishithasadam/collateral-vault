#!/bin/bash
# Troubleshooting script for frontend

cd ~/solana-projects/collateral_vault/frontend || exit 1

echo "🔍 Frontend Troubleshooting"
echo "============================"
echo ""

# 1. Check if index.html exists
echo "1. Checking index.html..."
if [ -f index.html ]; then
  echo "   ✅ index.html exists"
  head -5 index.html
else
  echo "   ❌ index.html MISSING - Creating it..."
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
  echo "   ✅ Created index.html"
fi

echo ""

# 2. Check if package.json is valid
echo "2. Checking package.json..."
if [ -f package.json ]; then
  if python3 -m json.tool package.json > /dev/null 2>&1; then
    echo "   ✅ package.json is valid JSON"
  else
    echo "   ❌ package.json is INVALID - needs fixing"
  fi
else
  echo "   ❌ package.json MISSING"
fi

echo ""

# 3. Check required source files
echo "3. Checking source files..."
files=("src/main.tsx" "src/App.tsx" "src/solana.ts" "src/components/VaultPanel.tsx" "src/components/WalletButton.tsx")
for file in "${files[@]}"; do
  if [ -f "$file" ]; then
    echo "   ✅ $file exists"
  else
    echo "   ❌ $file MISSING"
  fi
done

echo ""

# 4. Check IDL file
echo "4. Checking IDL file..."
if [ -f src/idl/collateral_vault.json ]; then
  echo "   ✅ IDL file exists"
elif [ -f ../../target/idl/collateral_vault.json ]; then
  echo "   ⚠️  IDL file not in frontend, but exists in target/"
  echo "   📋 Copying IDL file..."
  mkdir -p src/idl
  cp ../../target/idl/collateral_vault.json src/idl/collateral_vault.json
  echo "   ✅ Copied IDL file"
else
  echo "   ⚠️  IDL file not found (may cause import errors)"
fi

echo ""

# 5. Check node_modules
echo "5. Checking dependencies..."
if [ -d node_modules ]; then
  echo "   ✅ node_modules exists"
  if [ -d node_modules/react ]; then
    echo "   ✅ React installed"
  else
    echo "   ⚠️  React not found - run: npm install"
  fi
else
  echo "   ❌ node_modules MISSING - run: npm install"
fi

echo ""

# 6. Check .env file
echo "6. Checking .env file..."
if [ -f .env ]; then
  echo "   ✅ .env exists"
  echo "   Contents:"
  cat .env | sed 's/^/      /'
else
  echo "   ⚠️  .env MISSING - Creating default..."
  cat > .env << 'ENVEOF'
VITE_API_URL=http://localhost:3000
VITE_RPC_URL=https://api.devnet.solana.com
VITE_PROGRAM_ID=DyrTSLcBo1UkUo62ahHva8z5WrYiBxVY51SqHf13L7hV
VITE_USDT_MINT=EPjFWdd5AufqSSqeM2qN1xzybapC8G4wEGGkZwyTDt1v
ENVEOF
  echo "   ✅ Created .env"
fi

echo ""
echo "============================"
echo "✅ Troubleshooting complete!"
echo ""
echo "Next steps:"
echo "  1. If any files were missing, they've been created"
echo "  2. Run: npm install (if node_modules is missing)"
echo "  3. Run: npm run dev"
echo "  4. Check the terminal for compilation errors"
echo ""



