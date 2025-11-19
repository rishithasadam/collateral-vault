import React from "react";
import { WalletButton } from "./components/WalletButton";
import { VaultPanel } from "./components/VaultPanel";

export default function App() {
  return (
    <div style={{ padding: 20 }}>
      <h1>Collateral Vault UI</h1>
      <WalletButton />
      <VaultPanel />
    </div>
  );
}
