#!/bin/bash
# Fix VaultPanel.tsx - it has wrong content

cd ~/solana-projects/collateral_vault/frontend || exit 1

echo "🔧 Fixing VaultPanel.tsx..."

# Check current content
echo "Current VaultPanel.tsx first few lines:"
head -5 src/components/VaultPanel.tsx 2>/dev/null || echo "File doesn't exist"

echo ""
echo "Creating correct VaultPanel.tsx..."

# Create a minimal working VaultPanel first
cat > src/components/VaultPanel.tsx << 'VAULTEOF'
import React, { useState, useEffect, useCallback } from "react";
import { useWallet, useConnection } from "@solana/wallet-adapter-react";
import { PublicKey } from "@solana/web3.js";
import { getAnchorProgram, USDT_MINT, PROGRAM_ID } from "../solana";
import "./VaultPanel.css";

export const VaultPanel: React.FC = () => {
  const { publicKey } = useWallet();
  const { connection } = useConnection();
  const [loading, setLoading] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [success, setSuccess] = useState<string | null>(null);

  // Vault state
  const [totalBalance, setTotalBalance] = useState<number>(0);
  const [lockedBalance, setLockedBalance] = useState<number>(0);
  const [availableBalance, setAvailableBalance] = useState<number>(0);
  const [vaultInitialized, setVaultInitialized] = useState(false);
  const [vaultPubkey, setVaultPubkey] = useState<string | null>(null);
  const [transactions, setTransactions] = useState<any[]>([]);

  // Backend API URL
  const API_URL = import.meta.env.VITE_API_URL || "http://localhost:3000";

  // Fetch vault balance from backend API
  const fetchVaultBalanceFromBackend = useCallback(async () => {
    if (!publicKey) return false;

    try {
      const response = await fetch(`${API_URL}/vault/balance/${publicKey.toBase58()}`);
      const result = await response.json();

      if (result.success && result.data) {
        const data = result.data;
        const total = Number(data.total_balance) / 1e6;
        const locked = Number(data.locked_balance) / 1e6;
        const available = Number(data.available_balance) / 1e6;

        setTotalBalance(total);
        setLockedBalance(locked);
        setAvailableBalance(available);
        setVaultInitialized(true);
        setVaultPubkey(data.vault_pubkey);
        return true;
      } else {
        setVaultInitialized(false);
        setTotalBalance(0);
        setLockedBalance(0);
        setAvailableBalance(0);
        setVaultPubkey(null);
        return false;
      }
    } catch (err: any) {
      console.error("Error fetching from backend:", err);
      return false;
    }
  }, [publicKey, API_URL]);

  // Fetch transaction history
  const fetchTransactions = useCallback(async () => {
    if (!publicKey) return;

    try {
      const response = await fetch(`${API_URL}/vault/transactions/${publicKey.toBase58()}`);
      const result = await response.json();

      if (result.success && result.data) {
        setTransactions(result.data);
      }
    } catch (err: any) {
      console.error("Error fetching transactions:", err);
    }
  }, [publicKey, API_URL]);

  // Fetch vault balance
  const fetchVaultBalance = useCallback(async () => {
    if (!publicKey) return;

    try {
      setLoading(true);
      setError(null);
      await fetchVaultBalanceFromBackend();
      await fetchTransactions();
    } catch (err: any) {
      console.error("Error fetching vault balance:", err);
      setError(err.message || "Failed to fetch vault balance");
    } finally {
      setLoading(false);
    }
  }, [publicKey, fetchVaultBalanceFromBackend, fetchTransactions]);

  // Initialize vault via backend
  const initializeVaultViaBackend = useCallback(async () => {
    if (!publicKey) {
      setError("Wallet not connected");
      return;
    }

    try {
      setLoading(true);
      setError(null);
      setSuccess(null);

      const response = await fetch(`${API_URL}/vault/initialize`, {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({
          owner_pubkey: publicKey.toBase58(),
        }),
      });

      const result = await response.json();

      if (result.success) {
        setSuccess(`Vault initialized: ${result.data}`);
        await fetchVaultBalance();
      } else {
        setError(result.error || "Failed to initialize vault");
      }
    } catch (err: any) {
      console.error("Error initializing vault via backend:", err);
      setError(err.message || "Failed to initialize vault");
    } finally {
      setLoading(false);
    }
  }, [publicKey, API_URL, fetchVaultBalance]);

  // Fetch balance on mount
  useEffect(() => {
    if (publicKey) {
      fetchVaultBalance();
      const interval = setInterval(fetchVaultBalance, 10000);
      return () => clearInterval(interval);
    }
  }, [publicKey, fetchVaultBalance]);

  if (!publicKey) {
    return (
      <div className="vault-panel">
        <p>Please connect your wallet to view vault balance</p>
      </div>
    );
  }

  return (
    <div className="vault-panel">
      <h2>Collateral Vault</h2>

      {/* Balance Display */}
      <div className="balance-section">
        <div className="balance-card">
          <h3>Total Balance</h3>
          <p className="balance-value">{totalBalance.toFixed(6)} USDT</p>
        </div>
        <div className="balance-card">
          <h3>Locked Balance</h3>
          <p className="balance-value locked">{lockedBalance.toFixed(6)} USDT</p>
        </div>
        <div className="balance-card">
          <h3>Available Balance</h3>
          <p className="balance-value available">{availableBalance.toFixed(6)} USDT</p>
        </div>
      </div>

      {/* Initialize Vault */}
      {!vaultInitialized && (
        <div className="action-section">
          <h3>Initialize Vault</h3>
          <p className="helper-text">
            Create a vault record in the database.
          </p>
          <button
            onClick={initializeVaultViaBackend}
            disabled={loading}
            className="btn btn-primary"
          >
            {loading ? "Initializing..." : "Initialize Vault (Backend)"}
          </button>
        </div>
      )}

      {/* Vault Info */}
      {vaultInitialized && vaultPubkey && (
        <div className="info-section">
          <p className="helper-text">
            <strong>Vault PDA:</strong> {vaultPubkey}
          </p>
        </div>
      )}

      {/* Transaction History */}
      {vaultInitialized && transactions.length > 0 && (
        <div className="transactions-section">
          <h3>Transaction History</h3>
          <div className="transactions-list">
            {transactions.map((tx) => (
              <div key={tx.id} className="transaction-item">
                <div className="transaction-type">
                  <span className={`badge ${tx.transaction_type === 'deposit' ? 'badge-success' : 'badge-warning'}`}>
                    {tx.transaction_type.toUpperCase()}
                  </span>
                </div>
                <div className="transaction-details">
                  <p><strong>Amount:</strong> {(Number(tx.amount) / 1e6).toFixed(6)} USDT</p>
                  {tx.signature && (
                    <p><strong>Signature:</strong> <code>{tx.signature.slice(0, 20)}...</code></p>
                  )}
                  {tx.created_at && (
                    <p><strong>Date:</strong> {new Date(tx.created_at).toLocaleString()}</p>
                  )}
                </div>
              </div>
            ))}
          </div>
        </div>
      )}

      {/* Status Messages */}
      {error && (
        <div className="alert alert-error">
          <strong>Error:</strong> {error}
        </div>
      )}
      {success && (
        <div className="alert alert-success">
          <strong>Success:</strong> {success}
        </div>
      )}

      {/* Refresh Button */}
      <button
        onClick={fetchVaultBalance}
        disabled={loading}
        className="btn btn-link"
      >
        Refresh Balance
      </button>
    </div>
  );
};
VAULTEOF

echo "✅ Fixed VaultPanel.tsx"
echo "📋 File size: $(wc -c < src/components/VaultPanel.tsx) bytes"



