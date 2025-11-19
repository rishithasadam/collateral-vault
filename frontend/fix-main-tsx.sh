#!/bin/bash
# Fix empty main.tsx file

cd ~/solana-projects/collateral_vault/frontend || exit 1

echo "🔧 Fixing main.tsx..."

cat > src/main.tsx << 'MAINEOF'
import React from "react";
import { createRoot } from "react-dom/client";
import App from "./App";
import { ConnectionProvider, WalletProvider } from "@solana/wallet-adapter-react";
import { PhantomWalletAdapter } from "@solana/wallet-adapter-wallets";
import { WalletModalProvider } from "@solana/wallet-adapter-react-ui";
import "@solana/wallet-adapter-react-ui/styles.css";

const RPC_URL = import.meta.env.VITE_RPC_URL || "https://api.devnet.solana.com";

const wallets = [new PhantomWalletAdapter()];

createRoot(document.getElementById("root")!).render(
  <ConnectionProvider endpoint={RPC_URL}>
    <WalletProvider wallets={wallets} autoConnect>
      <WalletModalProvider>
        <App />
      </WalletModalProvider>
    </WalletProvider>
  </ConnectionProvider>
);
MAINEOF

echo "✅ Fixed main.tsx"
echo "📋 File size: $(wc -c < src/main.tsx) bytes"

# Also check other critical files
echo ""
echo "Checking other files..."
if [ ! -f src/components/WalletButton.tsx ]; then
  echo "⚠️  Creating WalletButton.tsx..."
  mkdir -p src/components
  cat > src/components/WalletButton.tsx << 'BTNEOF'
import React from "react";
import { WalletMultiButton } from "@solana/wallet-adapter-react-ui";

export const WalletButton: React.FC = () => <WalletMultiButton />;
BTNEOF
fi

if [ ! -f src/components/VaultPanel.tsx ] || [ ! -s src/components/VaultPanel.tsx ]; then
  echo "⚠️  VaultPanel.tsx is missing or empty - you may need to copy it from Windows"
fi

echo ""
echo "✅ Done! Restart the dev server (Ctrl+C then npm run dev)"



