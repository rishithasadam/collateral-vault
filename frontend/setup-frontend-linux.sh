#!/bin/bash
# Complete frontend setup for Linux

cd ~/solana-projects/collateral_vault/frontend || exit 1

echo "🔧 Setting up frontend..."

# 1. Fix package.json
echo "📦 Fixing package.json..."
cat > package.json << 'PKGEOF'
{
  "name": "collateral-vault-frontend",
  "version": "0.1.0",
  "type": "module",
  "scripts": {
    "dev": "vite",
    "build": "vite build",
    "preview": "vite preview"
  },
  "dependencies": {
    "react": "^18.2.0",
    "react-dom": "^18.2.0",
    "@solana/wallet-adapter-react": "^0.15.35",
    "@solana/wallet-adapter-react-ui": "^0.9.35",
    "@solana/wallet-adapter-wallets": "^0.19.32",
    "@solana/web3.js": "^1.87.6",
    "@solana/spl-token": "^0.3.9",
    "@coral-xyz/anchor": "^0.29.0"
  },
  "devDependencies": {
    "@types/react": "^18.2.43",
    "@types/react-dom": "^18.2.17",
    "@vitejs/plugin-react": "^4.2.1",
    "typescript": "^5.3.3",
    "vite": "^5.0.8"
  }
}
PKGEOF

# 2. Create index.html
echo "📄 Creating index.html..."
cat > index.html << 'HTMLEOF'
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
HTMLEOF

# 3. Create vite.config.ts if missing
if [ ! -f vite.config.ts ]; then
  echo "⚙️  Creating vite.config.ts..."
  cat > vite.config.ts << 'VITEEOF'
import { defineConfig } from "vite";
import react from "@vitejs/plugin-react";

export default defineConfig({
  plugins: [react()],
});
VITEEOF
fi

# 4. Ensure IDL directory exists
echo "📋 Checking IDL file..."
mkdir -p src/idl
if [ ! -f src/idl/collateral_vault.json ]; then
  if [ -f ../../target/idl/collateral_vault.json ]; then
    cp ../../target/idl/collateral_vault.json src/idl/collateral_vault.json
    echo "✅ Copied IDL file"
  else
    echo "⚠️  IDL file not found. You may need to build the Anchor program first."
  fi
fi

# 5. Create .env if missing
if [ ! -f .env ]; then
  echo "🔐 Creating .env file..."
  cat > .env << 'ENVEOF'
VITE_API_URL=http://localhost:3000
VITE_RPC_URL=https://api.devnet.solana.com
VITE_PROGRAM_ID=DyrTSLcBo1UkUo62ahHva8z5WrYiBxVY51SqHf13L7hV
VITE_USDT_MINT=EPjFWdd5AufqSSqeM2qN1xzybapC8G4wEGGkZwyTDt1v
ENVEOF
fi

echo "✅ Frontend setup complete!"
echo ""
echo "📋 Next steps:"
echo "   1. npm install"
echo "   2. npm run dev"
echo ""



