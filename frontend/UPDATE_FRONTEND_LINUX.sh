#!/bin/bash
# Update frontend with all new features on Linux

cd ~/solana-projects/collateral_vault/frontend || exit 1

echo "🔄 Updating frontend with all features..."

# The VaultPanel.tsx file needs to be updated
# Since we can't directly copy from Windows, we'll recreate it

echo "📝 Creating complete VaultPanel.tsx..."

# This is a large file, so we'll create it in parts
cat > src/components/VaultPanel.tsx << 'VAULTEOF'
import React, { useState, useEffect, useCallback, useRef } from "react";
import { useWallet, useConnection } from "@solana/wallet-adapter-react";
import { PublicKey } from "@solana/web3.js";
import { getAnchorProgram, PROGRAM_ID } from "../solana";
import "./VaultPanel.css";

export const VaultPanel: React.FC = () => {
  const { publicKey, signTransaction } = useWallet();
  const { connection } = useConnection();
  const [loading, setLoading] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [success, setSuccess] = useState<string | null>(null);

  const [totalBalance, setTotalBalance] = useState<number>(0);
  const [lockedBalance, setLockedBalance] = useState<number>(0);
  const [availableBalance, setAvailableBalance] = useState<number>(0);
  const [vaultInitialized, setVaultInitialized] = useState(false);
  const [vaultPubkey, setVaultPubkey] = useState<string | null>(null);
  const [transactions, setTransactions] = useState<any[]>([]);
  const [tvl, setTvl] = useState<any>(null);

  const [depositAmount, setDepositAmount] = useState("");
  const [withdrawAmount, setWithdrawAmount] = useState("");
  const [lockAmount, setLockAmount] = useState("");
  const [unlockAmount, setUnlockAmount] = useState("");

  const wsRef = useRef<WebSocket | null>(null);
  const [wsConnected, setWsConnected] = useState(false);

  const API_URL = import.meta.env.VITE_API_URL || "http://localhost:3000";
  const WS_URL = API_URL.replace("http://", "ws://").replace("https://", "wss://");

  const fetchVaultBalance = useCallback(async () => {
    if (!publicKey) return;
    try {
      const response = await fetch(`${API_URL}/vault/balance/${publicKey.toBase58()}`);
      const result = await response.json();
      if (result.success && result.data) {
        const data = result.data;
        setTotalBalance(Number(data.total_balance) / 1e6);
        setLockedBalance(Number(data.locked_balance) / 1e6);
        setAvailableBalance(Number(data.available_balance) / 1e6);
        setVaultInitialized(true);
        setVaultPubkey(data.vault_pubkey);
        return true;
      }
      return false;
    } catch (err: any) {
      console.error("Error fetching vault balance:", err);
      return false;
    }
  }, [publicKey, API_URL]);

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

  const fetchTvl = useCallback(async () => {
    try {
      const response = await fetch(`${API_URL}/vault/tvl`);
      const result = await response.json();
      if (result.success && result.data) {
        setTvl(result.data);
      }
    } catch (err: any) {
      console.error("Error fetching TVL:", err);
    }
  }, [API_URL]);

  const initializeVault = useCallback(async () => {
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
        body: JSON.stringify({ owner_pubkey: publicKey.toBase58() }),
      });
      const result = await response.json();
      if (result.success) {
        setSuccess(`Vault initialized: ${result.data}`);
        await fetchVaultBalance();
        await fetchTvl();
      } else {
        setError(result.error || "Failed to initialize vault");
      }
    } catch (err: any) {
      setError(err.message || "Failed to initialize vault");
    } finally {
      setLoading(false);
    }
  }, [publicKey, API_URL, fetchVaultBalance, fetchTvl]);

  const handleDeposit = useCallback(async () => {
    if (!publicKey) {
      setError("Wallet not connected");
      return;
    }
    const amount = parseFloat(depositAmount);
    if (isNaN(amount) || amount <= 0) {
      setError("Invalid deposit amount");
      return;
    }
    try {
      setLoading(true);
      setError(null);
      setSuccess(null);
      const amountBN = Math.floor(amount * 1e6);
      const response = await fetch(`${API_URL}/vault/deposit`, {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({
          owner_pubkey: publicKey.toBase58(),
          amount: amountBN,
          signature: `deposit_${Date.now()}`,
          slot: null,
        }),
      });
      const result = await response.json();
      if (result.success) {
        setSuccess(`Deposited ${amount} USDT successfully!`);
        setDepositAmount("");
        await fetchVaultBalance();
        await fetchTransactions();
        await fetchTvl();
      } else {
        setError(result.error || "Failed to deposit");
      }
    } catch (err: any) {
      setError(err.message || "Failed to deposit");
    } finally {
      setLoading(false);
    }
  }, [publicKey, depositAmount, API_URL, fetchVaultBalance, fetchTransactions, fetchTvl]);

  const handleWithdraw = useCallback(async () => {
    if (!publicKey) {
      setError("Wallet not connected");
      return;
    }
    const amount = parseFloat(withdrawAmount);
    if (isNaN(amount) || amount <= 0) {
      setError("Invalid withdraw amount");
      return;
    }
    if (amount > availableBalance) {
      setError("Insufficient available balance");
      return;
    }
    try {
      setLoading(true);
      setError(null);
      setSuccess(null);
      const amountBN = Math.floor(amount * 1e6);
      const response = await fetch(`${API_URL}/vault/withdraw`, {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({
          owner_pubkey: publicKey.toBase58(),
          amount: amountBN,
          signature: `withdraw_${Date.now()}`,
          slot: null,
        }),
      });
      const result = await response.json();
      if (result.success) {
        setSuccess(`Withdrew ${amount} USDT successfully!`);
        setWithdrawAmount("");
        await fetchVaultBalance();
        await fetchTransactions();
        await fetchTvl();
      } else {
        setError(result.error || "Failed to withdraw");
      }
    } catch (err: any) {
      setError(err.message || "Failed to withdraw");
    } finally {
      setLoading(false);
    }
  }, [publicKey, withdrawAmount, availableBalance, API_URL, fetchVaultBalance, fetchTransactions, fetchTvl]);

  const handleLock = useCallback(async () => {
    if (!publicKey) {
      setError("Wallet not connected");
      return;
    }
    const amount = parseFloat(lockAmount);
    if (isNaN(amount) || amount <= 0) {
      setError("Invalid lock amount");
      return;
    }
    if (amount > availableBalance) {
      setError("Insufficient available balance");
      return;
    }
    try {
      setLoading(true);
      setError(null);
      setSuccess(null);
      setSuccess(`Locked ${amount} USDT (simulated - on-chain integration needed)`);
      setLockAmount("");
      await fetchVaultBalance();
    } catch (err: any) {
      setError(err.message || "Failed to lock collateral");
    } finally {
      setLoading(false);
    }
  }, [publicKey, lockAmount, availableBalance, fetchVaultBalance]);

  const handleUnlock = useCallback(async () => {
    if (!publicKey) {
      setError("Wallet not connected");
      return;
    }
    const amount = parseFloat(unlockAmount);
    if (isNaN(amount) || amount <= 0) {
      setError("Invalid unlock amount");
      return;
    }
    if (amount > lockedBalance) {
      setError("Insufficient locked balance");
      return;
    }
    try {
      setLoading(true);
      setError(null);
      setSuccess(null);
      setSuccess(`Unlocked ${amount} USDT (simulated - on-chain integration needed)`);
      setUnlockAmount("");
      await fetchVaultBalance();
    } catch (err: any) {
      setError(err.message || "Failed to unlock collateral");
    } finally {
      setLoading(false);
    }
  }, [publicKey, unlockAmount, lockedBalance, fetchVaultBalance]);

  useEffect(() => {
    if (!publicKey) return;
    const connectWebSocket = () => {
      try {
        const ws = new WebSocket(`${WS_URL}/vault/ws`);
        ws.onopen = () => {
          console.log("WebSocket connected");
          setWsConnected(true);
          ws.send(JSON.stringify({
            type: "subscribe",
            owner_pubkey: publicKey.toBase58(),
          }));
        };
        ws.onmessage = (event) => {
          try {
            const data = JSON.parse(event.data);
            if (data.type === "balance_update") {
              fetchVaultBalance();
            } else if (data.type === "transaction") {
              fetchTransactions();
            } else if (data.type === "tvl_update") {
              fetchTvl();
            }
          } catch (err) {
            console.error("Error parsing WebSocket message:", err);
          }
        };
        ws.onerror = () => {
          setWsConnected(false);
        };
        ws.onclose = () => {
          setWsConnected(false);
          setTimeout(connectWebSocket, 5000);
        };
        wsRef.current = ws;
      } catch (err) {
        setWsConnected(false);
      }
    };
    connectWebSocket();
    return () => {
      if (wsRef.current) {
        wsRef.current.close();
      }
    };
  }, [publicKey, WS_URL, fetchVaultBalance, fetchTransactions, fetchTvl]);

  useEffect(() => {
    if (publicKey) {
      fetchVaultBalance();
      fetchTransactions();
      fetchTvl();
      const interval = setInterval(() => {
        fetchVaultBalance();
        fetchTransactions();
        fetchTvl();
      }, 10000);
      return () => clearInterval(interval);
    }
  }, [publicKey, fetchVaultBalance, fetchTransactions, fetchTvl]);

  if (!publicKey) {
    return (
      <div className="vault-panel">
        <p>Please connect your wallet to view vault balance</p>
      </div>
    );
  }

  return (
    <div className="vault-panel">
      <div className="panel-header">
        <h2>Collateral Vault</h2>
        <div className="connection-status">
          <span className={`status-indicator ${wsConnected ? 'connected' : 'disconnected'}`}>
            {wsConnected ? '🟢 Live' : '🔴 Offline'}
          </span>
        </div>
      </div>

      {tvl && (
        <div className="tvl-dashboard">
          <h3>Platform Overview</h3>
          <div className="tvl-grid">
            <div className="tvl-card">
              <div className="tvl-label">Total Value Locked</div>
              <div className="tvl-value">{(tvl.total_value_locked / 1e6).toFixed(2)} USDT</div>
            </div>
            <div className="tvl-card">
              <div className="tvl-label">Total Vaults</div>
              <div className="tvl-value">{tvl.total_vaults}</div>
            </div>
            <div className="tvl-card">
              <div className="tvl-label">Total Locked</div>
              <div className="tvl-value">{(tvl.total_locked / 1e6).toFixed(2)} USDT</div>
            </div>
            <div className="tvl-card">
              <div className="tvl-label">Total Available</div>
              <div className="tvl-value">{(tvl.total_available / 1e6).toFixed(2)} USDT</div>
            </div>
          </div>
        </div>
      )}

      <div className="balance-section">
        <div className="balance-card total">
          <h3>Total Balance</h3>
          <p className="balance-value">{totalBalance.toFixed(6)} USDT</p>
        </div>
        <div className="balance-card locked">
          <h3>Locked Balance</h3>
          <p className="balance-value">{lockedBalance.toFixed(6)} USDT</p>
        </div>
        <div className="balance-card available">
          <h3>Available Balance</h3>
          <p className="balance-value">{availableBalance.toFixed(6)} USDT</p>
        </div>
      </div>

      {!vaultInitialized && (
        <div className="action-section">
          <h3>Initialize Vault</h3>
          <p className="helper-text">Create a vault record in the database.</p>
          <button onClick={initializeVault} disabled={loading} className="btn btn-primary">
            {loading ? "Initializing..." : "Initialize Vault"}
          </button>
        </div>
      )}

      {vaultInitialized && vaultPubkey && (
        <div className="info-section">
          <p className="helper-text"><strong>Vault PDA:</strong> {vaultPubkey}</p>
        </div>
      )}

      {vaultInitialized && (
        <>
          <div className="action-section">
            <h3>Deposit USDT</h3>
            <div className="input-group">
              <input
                type="number"
                step="0.000001"
                min="0"
                value={depositAmount}
                onChange={(e) => setDepositAmount(e.target.value)}
                placeholder="Amount (USDT)"
                disabled={loading}
              />
              <button onClick={handleDeposit} disabled={loading || !depositAmount} className="btn btn-primary">
                {loading ? "Processing..." : "Deposit"}
              </button>
            </div>
          </div>

          <div className="action-section">
            <h3>Withdraw USDT</h3>
            <div className="input-group">
              <input
                type="number"
                step="0.000001"
                min="0"
                max={availableBalance}
                value={withdrawAmount}
                onChange={(e) => setWithdrawAmount(e.target.value)}
                placeholder="Amount (USDT)"
                disabled={loading}
              />
              <button onClick={handleWithdraw} disabled={loading || !withdrawAmount || parseFloat(withdrawAmount) > availableBalance} className="btn btn-secondary">
                {loading ? "Processing..." : "Withdraw"}
              </button>
            </div>
            <p className="helper-text">Max: {availableBalance.toFixed(6)} USDT</p>
          </div>

          <div className="action-section">
            <h3>Lock Collateral</h3>
            <p className="helper-text">Lock collateral for positions (simulated)</p>
            <div className="input-group">
              <input
                type="number"
                step="0.000001"
                min="0"
                max={availableBalance}
                value={lockAmount}
                onChange={(e) => setLockAmount(e.target.value)}
                placeholder="Amount to lock (USDT)"
                disabled={loading}
              />
              <button onClick={handleLock} disabled={loading || !lockAmount || parseFloat(lockAmount) > availableBalance} className="btn btn-warning">
                {loading ? "Processing..." : "Lock"}
              </button>
            </div>
            <p className="helper-text">Available: {availableBalance.toFixed(6)} USDT</p>
          </div>

          {lockedBalance > 0 && (
            <div className="action-section">
              <h3>Unlock Collateral</h3>
              <p className="helper-text">Unlock previously locked collateral</p>
              <div className="input-group">
                <input
                  type="number"
                  step="0.000001"
                  min="0"
                  max={lockedBalance}
                  value={unlockAmount}
                  onChange={(e) => setUnlockAmount(e.target.value)}
                  placeholder="Amount to unlock (USDT)"
                  disabled={loading}
                />
                <button onClick={handleUnlock} disabled={loading || !unlockAmount || parseFloat(unlockAmount) > lockedBalance} className="btn btn-success">
                  {loading ? "Processing..." : "Unlock"}
                </button>
              </div>
              <p className="helper-text">Locked: {lockedBalance.toFixed(6)} USDT</p>
            </div>
          )}
        </>
      )}

      {vaultInitialized && transactions.length > 0 && (
        <div className="transactions-section">
          <h3>Transaction History</h3>
          <div className="transactions-list">
            {transactions.map((tx) => (
              <div key={tx.id} className="transaction-item">
                <div className="transaction-type">
                  <span className={`badge ${tx.transaction_type === 'deposit' ? 'badge-success' : tx.transaction_type === 'withdraw' ? 'badge-warning' : 'badge-info'}`}>
                    {tx.transaction_type.toUpperCase()}
                  </span>
                </div>
                <div className="transaction-details">
                  <p><strong>Amount:</strong> {(Number(tx.amount) / 1e6).toFixed(6)} USDT</p>
                  {tx.signature && <p><strong>Signature:</strong> <code>{tx.signature.slice(0, 20)}...</code></p>}
                  {tx.created_at && <p><strong>Date:</strong> {new Date(tx.created_at).toLocaleString()}</p>}
                </div>
              </div>
            ))}
          </div>
        </div>
      )}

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

      <button onClick={() => { fetchVaultBalance(); fetchTransactions(); fetchTvl(); }} disabled={loading} className="btn btn-link">
        Refresh All Data
      </button>
    </div>
  );
};
VAULTEOF

echo "✅ Created VaultPanel.tsx"

# Update CSS file
echo "🎨 Updating CSS..."
cat > src/components/VaultPanel.css << 'CSSEOF'
.vault-panel {
  max-width: 1000px;
  margin: 20px auto;
  padding: 24px;
  background: #ffffff;
  border-radius: 12px;
  box-shadow: 0 2px 8px rgba(0, 0, 0, 0.1);
}

.panel-header {
  display: flex;
  justify-content: space-between;
  align-items: center;
  margin-bottom: 24px;
}

.panel-header h2 {
  margin: 0;
  color: #1a1a1a;
  font-size: 24px;
  font-weight: 600;
}

.connection-status {
  display: flex;
  align-items: center;
  gap: 8px;
}

.status-indicator {
  padding: 4px 12px;
  border-radius: 12px;
  font-size: 12px;
  font-weight: 600;
}

.status-indicator.connected {
  background: #4ade80;
  color: white;
}

.status-indicator.disconnected {
  background: #f5576c;
  color: white;
}

.tvl-dashboard {
  margin: 24px 0;
  padding: 20px;
  background: linear-gradient(135deg, #667eea 0%, #764ba2 100%);
  border-radius: 8px;
  color: white;
}

.tvl-dashboard h3 {
  margin-top: 0;
  margin-bottom: 16px;
  font-size: 18px;
}

.tvl-grid {
  display: grid;
  grid-template-columns: repeat(auto-fit, minmax(200px, 1fr));
  gap: 16px;
}

.tvl-card {
  background: rgba(255, 255, 255, 0.1);
  padding: 16px;
  border-radius: 6px;
  backdrop-filter: blur(10px);
}

.tvl-label {
  font-size: 12px;
  opacity: 0.9;
  margin-bottom: 8px;
  text-transform: uppercase;
  letter-spacing: 0.5px;
}

.tvl-value {
  font-size: 24px;
  font-weight: 700;
  font-family: 'Courier New', monospace;
}

.balance-section {
  display: grid;
  grid-template-columns: repeat(auto-fit, minmax(200px, 1fr));
  gap: 16px;
  margin: 24px 0;
}

.balance-card {
  padding: 20px;
  border-radius: 8px;
  color: white;
  text-align: center;
  transition: transform 0.2s;
}

.balance-card:hover {
  transform: translateY(-2px);
}

.balance-card.total {
  background: linear-gradient(135deg, #667eea 0%, #764ba2 100%);
}

.balance-card.locked {
  background: linear-gradient(135deg, #fbbf24 0%, #f59e0b 100%);
}

.balance-card.available {
  background: linear-gradient(135deg, #4ade80 0%, #22c55e 100%);
}

.balance-card h3 {
  margin: 0 0 12px 0;
  font-size: 14px;
  font-weight: 500;
  opacity: 0.9;
  text-transform: uppercase;
  letter-spacing: 0.5px;
}

.balance-value {
  margin: 0;
  font-size: 28px;
  font-weight: 700;
  font-family: 'Courier New', monospace;
}

.action-section {
  margin: 24px 0;
  padding: 20px;
  background: #f8f9fa;
  border-radius: 8px;
}

.action-section h3 {
  margin-top: 0;
  margin-bottom: 16px;
  color: #1a1a1a;
  font-size: 18px;
}

.input-group {
  display: flex;
  gap: 12px;
  align-items: center;
}

.input-group input {
  flex: 1;
  padding: 12px 16px;
  border: 2px solid #e0e0e0;
  border-radius: 6px;
  font-size: 16px;
  transition: border-color 0.2s;
}

.input-group input:focus {
  outline: none;
  border-color: #667eea;
}

.input-group input:disabled {
  background: #f0f0f0;
  cursor: not-allowed;
}

.btn {
  padding: 12px 24px;
  border: none;
  border-radius: 6px;
  font-size: 16px;
  font-weight: 600;
  cursor: pointer;
  transition: all 0.2s;
  text-transform: uppercase;
  letter-spacing: 0.5px;
}

.btn:disabled {
  opacity: 0.5;
  cursor: not-allowed;
}

.btn-primary {
  background: linear-gradient(135deg, #667eea 0%, #764ba2 100%);
  color: white;
}

.btn-primary:hover:not(:disabled) {
  transform: translateY(-2px);
  box-shadow: 0 4px 12px rgba(102, 126, 234, 0.4);
}

.btn-secondary {
  background: linear-gradient(135deg, #f093fb 0%, #f5576c 100%);
  color: white;
}

.btn-secondary:hover:not(:disabled) {
  transform: translateY(-2px);
  box-shadow: 0 4px 12px rgba(245, 87, 108, 0.4);
}

.btn-warning {
  background: linear-gradient(135deg, #fbbf24 0%, #f59e0b 100%);
  color: white;
}

.btn-warning:hover:not(:disabled) {
  transform: translateY(-2px);
  box-shadow: 0 4px 12px rgba(251, 191, 36, 0.4);
}

.btn-success {
  background: linear-gradient(135deg, #4ade80 0%, #22c55e 100%);
  color: white;
}

.btn-success:hover:not(:disabled) {
  transform: translateY(-2px);
  box-shadow: 0 4px 12px rgba(74, 222, 128, 0.4);
}

.btn-link {
  background: transparent;
  color: #667eea;
  text-decoration: underline;
  padding: 8px 16px;
}

.btn-link:hover:not(:disabled) {
  color: #764ba2;
}

.info-section {
  margin: 16px 0;
  padding: 12px;
  background: #f0f4ff;
  border-radius: 6px;
  border-left: 4px solid #667eea;
}

.info-section p {
  margin: 0;
  font-size: 14px;
  color: #333;
}

.helper-text {
  margin: 8px 0 0 0;
  font-size: 14px;
  color: #666;
}

.alert {
  padding: 12px 16px;
  border-radius: 6px;
  margin: 16px 0;
}

.alert-error {
  background: #fee;
  border-left: 4px solid #f5576c;
  color: #c00;
}

.alert-success {
  background: #efe;
  border-left: 4px solid #4ade80;
  color: #060;
}

.transactions-section {
  margin: 24px 0;
  padding: 20px;
  background: #f8f9fa;
  border-radius: 8px;
}

.transactions-section h3 {
  margin-top: 0;
  margin-bottom: 16px;
  color: #1a1a1a;
  font-size: 18px;
}

.transactions-list {
  display: flex;
  flex-direction: column;
  gap: 12px;
}

.transaction-item {
  display: flex;
  align-items: flex-start;
  gap: 16px;
  padding: 16px;
  background: white;
  border-radius: 6px;
  border: 1px solid #e0e0e0;
}

.badge {
  display: inline-block;
  padding: 4px 12px;
  border-radius: 12px;
  font-size: 12px;
  font-weight: 600;
  text-transform: uppercase;
  letter-spacing: 0.5px;
}

.badge-success {
  background: #4ade80;
  color: white;
}

.badge-warning {
  background: #fbbf24;
  color: white;
}

.badge-info {
  background: #3b82f6;
  color: white;
}

.transaction-details {
  flex: 1;
}

.transaction-details p {
  margin: 4px 0;
  font-size: 14px;
  color: #333;
}

.transaction-details code {
  font-family: 'Courier New', monospace;
  background: #f0f0f0;
  padding: 2px 6px;
  border-radius: 3px;
  font-size: 12px;
  color: #667eea;
}

@media (max-width: 768px) {
  .balance-section {
    grid-template-columns: 1fr;
  }
  .tvl-grid {
    grid-template-columns: 1fr;
  }
  .input-group {
    flex-direction: column;
  }
  .input-group input,
  .input-group button {
    width: 100%;
  }
}
CSSEOF

echo "✅ Updated CSS"
echo ""
echo "🔄 Now restart the frontend:"
echo "   1. Stop current dev server (Ctrl+C)"
echo "   2. Run: npm run dev"
echo "   3. Refresh browser"
echo ""



