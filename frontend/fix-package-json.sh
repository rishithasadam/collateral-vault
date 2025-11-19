#!/bin/bash
# Fix package.json on Linux system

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

echo "✅ Fixed package.json"
echo "📋 Verifying JSON validity..."
node -e "JSON.parse(require('fs').readFileSync('package.json', 'utf8')); console.log('✅ JSON is valid!')" 2>/dev/null || echo "⚠️  Node.js not available, but file created"



