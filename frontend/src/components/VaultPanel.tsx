import React, { useState, useEffect, useCallback } from "react";
import { useWallet, useConnection } from "@solana/wallet-adapter-react";
import { PublicKey } from "@solana/web3.js";
import "./VaultPanel.css";

const API_URL = import.meta.env.VITE_API_URL || "http://localhost:3000";

interface VaultBalance {
  owner_pubkey: string;
  vault_pubkey: string;
  total_balance: number;
  locked_balance: number;
  available_balance: number;
  total_deposited: number;
  total_withdrawn: number;
}

interface Transaction {
  id: number;
  transaction_type: string;
  amount: number;
  signature: string;
  created_at?: string;
}

interface TVLMetrics {
  total_value_locked: number;
  total_locked: number;
  total_available: number;
  total_vaults: number;
}

export const VaultPanel: React.FC = () => {
  const { publicKey } = useWallet();
  const { connection } = useConnection();

  const [vaultInitialized, setVaultInitialized] = useState(false);
  const [vaultPubkey, setVaultPubkey] = useState<string>("");
  const [totalBalance, setTotalBalance] = useState(0);
  const [lockedBalance, setLockedBalance] = useState(0);
  const [availableBalance, setAvailableBalance] = useState(0);
  const [loading, setLoading] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [success, setSuccess] = useState<string | null>(null);
  const [transactions, setTransactions] = useState<Transaction[]>([]);
  const [tvlMetrics, setTvlMetrics] = useState<TVLMetrics>({
    total_value_locked: 0,
    total_locked: 0,
    total_available: 0,
    total_vaults: 0,
  });
  const [wsStatus, setWsStatus] = useState<"Live" | "Offline">("Offline");
  const [wsReconnect, setWsReconnect] = useState(0);

  // Form states
  const [depositAmount, setDepositAmount] = useState("");
  const [withdrawAmount, setWithdrawAmount] = useState("");
  const [lockAmount, setLockAmount] = useState("");
  const [unlockAmount, setUnlockAmount] = useState("");
  const [transferAmount, setTransferAmount] = useState("");
  const [transferTo, setTransferTo] = useState("");
  const [activeTab, setActiveTab] = useState<"overview" | "actions" | "history">("overview");

  /**
   * Fetch TVL metrics
   */
  const fetchTvl = useCallback(async () => {
    try {
      const response = await fetch(`${API_URL}/vault/tvl`);
      const result = await response.json();
      if (result.success && result.data) {
        setTvlMetrics({
          total_value_locked: result.data.total_value_locked / 1e6,
          total_locked: result.data.total_locked / 1e6,
          total_available: result.data.total_available / 1e6,
          total_vaults: result.data.total_vaults,
        });
      }
    } catch (err) {
      console.error("Error fetching TVL:", err);
    }
  }, []);

  /**
   * Fetch vault balance from backend
   */
  const fetchVaultBalanceFromBackend = useCallback(async (): Promise<boolean> => {
    if (!publicKey) return false;

    try {
      const response = await fetch(`${API_URL}/vault/balance/${publicKey.toBase58()}`);
      const result = await response.json();

      if (result.success && result.data) {
        const balance = result.data;
        setTotalBalance(balance.total_balance / 1e6);
        setLockedBalance(balance.locked_balance / 1e6);
        setAvailableBalance(balance.available_balance / 1e6);
        setVaultPubkey(balance.vault_pubkey);
        setVaultInitialized(true);
        return true;
      } else if (result.error?.includes("not found")) {
        setVaultInitialized(false);
        return false;
      }
      return false;
    } catch (err) {
      console.error("Error fetching from backend:", err);
      return false;
    }
  }, [publicKey]);

  /**
   * Fetch transactions
   */
  const fetchTransactions = useCallback(async () => {
    if (!publicKey) return;

    try {
      const response = await fetch(`${API_URL}/vault/transactions/${publicKey.toBase58()}`);
      const result = await response.json();

      if (result.success && result.data) {
        setTransactions(result.data);
      }
    } catch (err) {
      console.error("Error fetching transactions:", err);
    }
  }, [publicKey]);

  /**
   * Main fetch function
   */
  const fetchVaultBalance = useCallback(async () => {
    if (!publicKey) return;

    try {
      setLoading(true);
      setError(null);

      await fetchVaultBalanceFromBackend();
      await fetchTransactions();
      await fetchTvl();
    } catch (err: any) {
      console.error("Error fetching vault balance:", err);
      setError(err.message || "Failed to fetch vault balance");
    } finally {
      setLoading(false);
    }
  }, [publicKey, fetchVaultBalanceFromBackend, fetchTransactions, fetchTvl]);

  /**
   * Initialize vault via backend
   */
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
        setSuccess("Vault initialized successfully!");
        setVaultPubkey(result.data || "");
        setVaultInitialized(true);
        await fetchVaultBalance();
      } else {
        setError(result.error || "Failed to initialize vault");
      }
    } catch (err: any) {
      console.error("Error initializing vault:", err);
      setError(err.message || "Failed to initialize vault");
    } finally {
      setLoading(false);
    }
  }, [publicKey, fetchVaultBalance]);

  /**
   * Handle deposit
   */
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
      console.error("Error depositing:", err);
      setError(err.message || "Failed to deposit");
    } finally {
      setLoading(false);
    }
  }, [publicKey, depositAmount, fetchVaultBalance, fetchTransactions, fetchTvl]);

  /**
   * Handle withdrawal
   */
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
      console.error("Error withdrawing:", err);
      setError(err.message || "Failed to withdraw");
    } finally {
      setLoading(false);
    }
  }, [publicKey, withdrawAmount, availableBalance, fetchVaultBalance, fetchTransactions, fetchTvl]);

  /**
   * Handle lock collateral
   */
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

      const amountBN = Math.floor(amount * 1e6);

      const response = await fetch(`${API_URL}/vault/lock`, {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({
          owner_pubkey: publicKey.toBase58(),
          amount: amountBN,
        }),
      });

      // Read response body once
      const responseText = await response.text();
      
      // Check if response is OK
      if (!response.ok) {
        let errorMsg = responseText || "Server error";
        if (response.status === 404) {
          errorMsg = "Endpoint not found. Is the backend running? Check: " + API_URL;
        } else if (response.status === 500) {
          errorMsg = "Server error: " + errorMsg;
        }
        throw new Error(`HTTP ${response.status}: ${errorMsg}`);
      }

      // Check if response has content
      if (!responseText || responseText.trim().length === 0) {
        throw new Error("Backend returned empty response. Is the backend running?");
      }

      // Check content type
      const contentType = response.headers.get("content-type");
      if (contentType && !contentType.includes("application/json")) {
        throw new Error(`Expected JSON but got: ${responseText.substring(0, 100)}`);
      }

      // Parse JSON
      let result;
      try {
        result = JSON.parse(responseText);
      } catch (parseError) {
        console.error("JSON parse error:", parseError);
        console.error("Response text:", responseText);
        throw new Error(`Invalid JSON response: ${responseText.substring(0, 100)}`);
      }

      if (result.success) {
        setSuccess(`Locked ${amount} USDT successfully!`);
        setLockAmount("");
        await fetchVaultBalance();
        await fetchTvl();
      } else {
        setError(result.error || "Failed to lock collateral");
      }
    } catch (err: any) {
      console.error("Error locking collateral:", err);
      console.error("Error details:", {
        message: err.message,
        stack: err.stack,
        name: err.name,
      });
      
      // More specific error messages
      if (err.message?.includes("JSON")) {
        setError("Backend returned invalid response. Is the backend running?");
      } else if (err.message?.includes("Failed to fetch")) {
        setError("Cannot connect to backend. Check if backend is running on " + API_URL);
      } else {
        setError(err.message || "Failed to lock collateral");
      }
    } finally {
      setLoading(false);
    }
  }, [publicKey, lockAmount, availableBalance, API_URL, fetchVaultBalance, fetchTvl]);

  /**
   * Handle unlock collateral
   */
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

      const amountBN = Math.floor(amount * 1e6);

      const response = await fetch(`${API_URL}/vault/unlock`, {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({
          owner_pubkey: publicKey.toBase58(),
          amount: amountBN,
        }),
      });

      // Read response body once
      const responseText = await response.text();
      
      // Check if response is OK
      if (!response.ok) {
        let errorMsg = responseText || "Server error";
        if (response.status === 404) {
          errorMsg = "Endpoint not found. Is the backend running? Check: " + API_URL;
        } else if (response.status === 500) {
          errorMsg = "Server error: " + errorMsg;
        }
        throw new Error(`HTTP ${response.status}: ${errorMsg}`);
      }

      // Check if response has content
      if (!responseText || responseText.trim().length === 0) {
        throw new Error("Backend returned empty response. Is the backend running?");
      }

      // Check content type
      const contentType = response.headers.get("content-type");
      if (contentType && !contentType.includes("application/json")) {
        throw new Error(`Expected JSON but got: ${responseText.substring(0, 100)}`);
      }

      // Parse JSON
      let result;
      try {
        result = JSON.parse(responseText);
      } catch (parseError) {
        console.error("JSON parse error:", parseError);
        console.error("Response text:", responseText);
        throw new Error(`Invalid JSON response: ${responseText.substring(0, 100)}`);
      }

      if (result.success) {
        setSuccess(`Unlocked ${amount} USDT successfully!`);
        setUnlockAmount("");
        await fetchVaultBalance();
        await fetchTvl();
      } else {
        setError(result.error || "Failed to unlock collateral");
      }
    } catch (err: any) {
      console.error("Error unlocking collateral:", err);
      console.error("Error details:", {
        message: err.message,
        stack: err.stack,
        name: err.name,
      });
      
      // More specific error messages
      if (err.message?.includes("JSON")) {
        setError("Backend returned invalid response. Is the backend running?");
      } else if (err.message?.includes("Failed to fetch")) {
        setError("Cannot connect to backend. Check if backend is running on " + API_URL);
      } else {
        setError(err.message || "Failed to unlock collateral");
      }
    } finally {
      setLoading(false);
    }
  }, [publicKey, unlockAmount, lockedBalance, API_URL, fetchVaultBalance, fetchTvl]);

  /**
   * Handle transfer
   */
  const handleTransfer = useCallback(async () => {
    if (!publicKey) {
      setError("Wallet not connected");
      return;
    }

    const amount = parseFloat(transferAmount);
    if (isNaN(amount) || amount <= 0) {
      setError("Invalid transfer amount");
      return;
    }

    if (amount > availableBalance) {
      setError("Insufficient available balance");
      return;
    }

    if (!transferTo || transferTo.length !== 44) {
      setError("Invalid recipient address");
      return;
    }

    try {
      setLoading(true);
      setError(null);
      setSuccess(null);

      const amountBN = Math.floor(amount * 1e6);

      const response = await fetch(`${API_URL}/vault/transfer`, {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({
          from_pubkey: publicKey.toBase58(),
          to_pubkey: transferTo,
          amount: amountBN,
          signature: `transfer_${Date.now()}`,
          slot: null,
        }),
      });

      const result = await response.json();

      if (result.success) {
        setSuccess(`Transferred ${amount} USDT to ${transferTo.slice(0, 8)}...${transferTo.slice(-8)}!`);
        setTransferAmount("");
        setTransferTo("");
        await fetchVaultBalance();
        await fetchTransactions();
        await fetchTvl();
      } else {
        setError(result.error || "Failed to transfer");
      }
    } catch (err: any) {
      console.error("Error transferring:", err);
      setError(err.message || "Failed to transfer");
    } finally {
      setLoading(false);
    }
  }, [publicKey, transferAmount, transferTo, availableBalance, fetchVaultBalance, fetchTransactions, fetchTvl]);

  /**
   * WebSocket connection
   */
  useEffect(() => {
    if (!publicKey) return;

    // Fix WebSocket URL construction
    let wsUrl: string;
    if (API_URL.startsWith("https://")) {
      wsUrl = API_URL.replace("https://", "wss://");
    } else if (API_URL.startsWith("http://")) {
      wsUrl = API_URL.replace("http://", "ws://");
    } else {
      // Default to ws://localhost:3000
      wsUrl = "ws://localhost:3000";
    }
    
    const ws = new WebSocket(`${wsUrl}/vault/ws`);
    console.log("🔌 Connecting to WebSocket:", `${wsUrl}/vault/ws`);

    ws.onopen = () => {
      console.log("✅ WebSocket connected");
      setWsStatus("Live");
      ws.send(JSON.stringify({ type: "subscribe" }));
    };

    ws.onmessage = (event) => {
      try {
        const data = JSON.parse(event.data);
        if (data.type === "tvl_update" && data.data) {
          setTvlMetrics({
            total_value_locked: data.data.total_value_locked / 1e6,
            total_locked: data.data.total_locked / 1e6,
            total_available: data.data.total_available / 1e6,
            total_vaults: data.data.total_vaults,
          });
        }
      } catch (err) {
        console.error("Error parsing WebSocket message:", err);
      }
    };

    ws.onerror = (error) => {
      console.error("❌ WebSocket error:", error);
      setWsStatus("Offline");
    };

    ws.onclose = (event) => {
      console.log("🔌 WebSocket closed:", event.code, event.reason);
      setWsStatus("Offline");
      
      // Try to reconnect after 5 seconds (only if not a normal closure)
      if (event.code !== 1000) {
        setTimeout(() => {
          if (publicKey) {
            console.log("🔄 Attempting WebSocket reconnect...");
            setWsReconnect(prev => prev + 1); // Trigger useEffect re-run
          }
        }, 5000);
      }
    };

    return () => {
      ws.close();
    };
  }, [publicKey, wsReconnect]);

  /**
   * Initial fetch
   */
  useEffect(() => {
    fetchVaultBalance();
    const interval = setInterval(fetchVaultBalance, 10000); // Refresh every 10s
    return () => clearInterval(interval);
  }, [fetchVaultBalance]);

  /**
   * Auto-clear messages
   */
  useEffect(() => {
    if (success) {
      const timer = setTimeout(() => setSuccess(null), 5000);
      return () => clearTimeout(timer);
    }
  }, [success]);

  useEffect(() => {
    if (error) {
      const timer = setTimeout(() => setError(null), 5000);
      return () => clearTimeout(timer);
    }
  }, [error]);

  if (!publicKey) {
    return (
      <div className="vault-panel">
        <div className="empty-state">
          <div className="empty-icon">🔐</div>
          <h2>Connect Your Wallet</h2>
          <p>Please connect your Solana wallet to access your vault</p>
        </div>
      </div>
    );
  }

  return (
    <div className="vault-panel">
      {/* Header */}
      <div className="vault-header">
        <div className="header-content">
          <h1>Collateral Vault</h1>
          <div className={`ws-status ${wsStatus === "Live" ? "live" : "offline"}`}>
            <span className="status-dot"></span>
            {wsStatus}
          </div>
        </div>
        <div className="wallet-address">
          {publicKey.toBase58().slice(0, 8)}...{publicKey.toBase58().slice(-8)}
        </div>
      </div>

      {/* Platform Overview */}
      <div className="platform-overview">
        <h2>Platform Overview</h2>
        <div className="metrics-grid">
          <div className="metric-card tvl">
            <div className="metric-icon">💰</div>
            <div className="metric-content">
              <div className="metric-label">Total Collateral</div>
              <div className="metric-value">${tvlMetrics.total_value_locked.toLocaleString("en-US", { minimumFractionDigits: 2, maximumFractionDigits: 2 })}</div>
            </div>
          </div>
          <div className="metric-card vaults">
            <div className="metric-icon">🏦</div>
            <div className="metric-content">
              <div className="metric-label">Total Vaults</div>
              <div className="metric-value">{tvlMetrics.total_vaults}</div>
            </div>
          </div>
          <div className="metric-card locked">
            <div className="metric-icon">🔒</div>
            <div className="metric-content">
              <div className="metric-label">Total Locked</div>
              <div className="metric-value">${tvlMetrics.total_locked.toLocaleString("en-US", { minimumFractionDigits: 2, maximumFractionDigits: 2 })}</div>
            </div>
          </div>
          <div className="metric-card available">
            <div className="metric-icon">✨</div>
            <div className="metric-content">
              <div className="metric-label">Total Available</div>
              <div className="metric-value">${tvlMetrics.total_available.toLocaleString("en-US", { minimumFractionDigits: 2, maximumFractionDigits: 2 })}</div>
            </div>
          </div>
        </div>
      </div>

      {/* Tabs */}
      <div className="tabs">
        <button
          className={`tab ${activeTab === "overview" ? "active" : ""}`}
          onClick={() => setActiveTab("overview")}
        >
          📊 Overview
        </button>
        <button
          className={`tab ${activeTab === "actions" ? "active" : ""}`}
          onClick={() => setActiveTab("actions")}
        >
          ⚡ Actions
        </button>
        <button
          className={`tab ${activeTab === "history" ? "active" : ""}`}
          onClick={() => setActiveTab("history")}
        >
          📜 History
        </button>
      </div>

      {/* Overview Tab */}
      {activeTab === "overview" && (
        <div className="tab-content">
          {!vaultInitialized ? (
            <div className="init-section">
              <div className="init-card">
                <h3>Initialize Your Vault</h3>
                <p>Create a new vault to start managing your collateral</p>
                <button
                  onClick={initializeVaultViaBackend}
                  disabled={loading}
                  className="btn btn-primary btn-large"
                >
                  {loading ? "Initializing..." : "🚀 Initialize Vault"}
                </button>
              </div>
            </div>
          ) : (
            <div className="balance-section">
              <div className="balance-cards">
                <div className="balance-card total">
                  <div className="card-header">
                    <span className="card-icon">💎</span>
                    <span className="card-title">Total Balance</span>
                  </div>
                  <div className="card-value">${totalBalance.toLocaleString("en-US", { minimumFractionDigits: 6, maximumFractionDigits: 6 })}</div>
                </div>
                <div className="balance-card locked">
                  <div className="card-header">
                    <span className="card-icon">🔒</span>
                    <span className="card-title">Locked</span>
                  </div>
                  <div className="card-value">${lockedBalance.toLocaleString("en-US", { minimumFractionDigits: 6, maximumFractionDigits: 6 })}</div>
                </div>
                <div className="balance-card available">
                  <div className="card-header">
                    <span className="card-icon">✨</span>
                    <span className="card-title">Available</span>
                  </div>
                  <div className="card-value">${availableBalance.toLocaleString("en-US", { minimumFractionDigits: 6, maximumFractionDigits: 6 })}</div>
                </div>
              </div>
              {vaultPubkey && (
                <div className="vault-info">
                  <div className="info-label">Vault PDA</div>
                  <div className="info-value">{vaultPubkey}</div>
                </div>
              )}
            </div>
          )}
        </div>
      )}

      {/* Actions Tab */}
      {activeTab === "actions" && vaultInitialized && (
        <div className="tab-content">
          <div className="actions-grid">
            {/* Deposit */}
            <div className="action-card">
              <div className="action-header">
                <span className="action-icon">⬇️</span>
                <h3>Deposit</h3>
              </div>
              <div className="action-form">
                <input
                  type="number"
                  step="0.000001"
                  min="0"
                  value={depositAmount}
                  onChange={(e) => setDepositAmount(e.target.value)}
                  placeholder="Amount (USDT)"
                  disabled={loading}
                  className="input"
                />
                <button
                  onClick={handleDeposit}
                  disabled={loading || !depositAmount}
                  className="btn btn-primary"
                >
                  {loading ? "Processing..." : "Deposit"}
                </button>
              </div>
            </div>

            {/* Withdraw */}
            <div className="action-card">
              <div className="action-header">
                <span className="action-icon">⬆️</span>
                <h3>Withdraw</h3>
              </div>
              <div className="action-form">
                <input
                  type="number"
                  step="0.000001"
                  min="0"
                  max={availableBalance}
                  value={withdrawAmount}
                  onChange={(e) => setWithdrawAmount(e.target.value)}
                  placeholder="Amount (USDT)"
                  disabled={loading}
                  className="input"
                />
                <button
                  onClick={handleWithdraw}
                  disabled={loading || !withdrawAmount || parseFloat(withdrawAmount) > availableBalance}
                  className="btn btn-secondary"
                >
                  {loading ? "Processing..." : "Withdraw"}
                </button>
                <div className="helper-text">Max: ${availableBalance.toFixed(6)}</div>
              </div>
            </div>

            {/* Lock */}
            <div className="action-card">
              <div className="action-header">
                <span className="action-icon">🔒</span>
                <h3>Lock Collateral</h3>
              </div>
              <div className="action-form">
                <input
                  type="number"
                  step="0.000001"
                  min="0"
                  max={availableBalance}
                  value={lockAmount}
                  onChange={(e) => setLockAmount(e.target.value)}
                  placeholder="Amount to lock (USDT)"
                  disabled={loading}
                  className="input"
                />
                <button
                  onClick={handleLock}
                  disabled={loading || !lockAmount || parseFloat(lockAmount) > availableBalance}
                  className="btn btn-warning"
                >
                  {loading ? "Locking..." : "Lock"}
                </button>
                <div className="helper-text">Available: ${availableBalance.toFixed(6)}</div>
              </div>
            </div>

            {/* Unlock - Always show, but disable if no locked balance */}
            <div className="action-card">
              <div className="action-header">
                <span className="action-icon">🔓</span>
                <h3>Unlock Collateral</h3>
              </div>
              <div className="action-form">
                <input
                  type="number"
                  step="0.000001"
                  min="0"
                  max={lockedBalance}
                  value={unlockAmount}
                  onChange={(e) => setUnlockAmount(e.target.value)}
                  placeholder="Amount to unlock (USDT)"
                  disabled={loading || lockedBalance === 0}
                  className="input"
                />
                <button
                  onClick={handleUnlock}
                  disabled={loading || lockedBalance === 0 || !unlockAmount || parseFloat(unlockAmount) > lockedBalance}
                  className="btn btn-info"
                >
                  {loading ? "Unlocking..." : lockedBalance === 0 ? "No Locked Balance" : "Unlock"}
                </button>
                <div className="helper-text">
                  {lockedBalance === 0 ? "No locked balance to unlock" : `Locked: ${lockedBalance.toFixed(6)} USDT`}
                </div>
              </div>
            </div>

            {/* Transfer */}
            <div className="action-card transfer-card">
              <div className="action-header">
                <span className="action-icon">💸</span>
                <h3>Transfer</h3>
              </div>
              <div className="action-form">
                <input
                  type="text"
                  value={transferTo}
                  onChange={(e) => setTransferTo(e.target.value)}
                  placeholder="Recipient address (44 chars)"
                  disabled={loading}
                  className="input"
                />
                <input
                  type="number"
                  step="0.000001"
                  min="0"
                  max={availableBalance}
                  value={transferAmount}
                  onChange={(e) => setTransferAmount(e.target.value)}
                  placeholder="Amount (USDT)"
                  disabled={loading}
                  className="input"
                />
                <button
                  onClick={handleTransfer}
                  disabled={loading || !transferAmount || !transferTo || parseFloat(transferAmount) > availableBalance}
                  className="btn btn-success"
                >
                  {loading ? "Transferring..." : "Transfer"}
                </button>
                <div className="helper-text">Max: ${availableBalance.toFixed(6)}</div>
              </div>
            </div>
          </div>
        </div>
      )}

      {/* History Tab */}
      {activeTab === "history" && vaultInitialized && (
        <div className="tab-content">
          <div className="transactions-section">
            <h3>Transaction History</h3>
            {transactions.length === 0 ? (
              <div className="empty-state">
                <div className="empty-icon">📭</div>
                <p>No transactions yet</p>
              </div>
            ) : (
              <div className="transactions-list">
                {transactions.map((tx) => (
                  <div key={tx.id} className={`transaction-item ${tx.transaction_type}`}>
                    <div className="tx-icon">
                      {tx.transaction_type === "deposit" && "⬇️"}
                      {tx.transaction_type === "withdraw" && "⬆️"}
                      {tx.transaction_type === "lock" && "🔒"}
                      {tx.transaction_type === "unlock" && "🔓"}
                      {tx.transaction_type === "transfer_in" && "💸"}
                      {tx.transaction_type === "transfer_out" && "💸"}
                    </div>
                    <div className="tx-details">
                      <div className="tx-type">{tx.transaction_type.toUpperCase().replace("_", " ")}</div>
                      <div className="tx-amount">${(tx.amount / 1e6).toLocaleString("en-US", { minimumFractionDigits: 6, maximumFractionDigits: 6 })}</div>
                      {tx.signature && (
                        <div className="tx-signature">{tx.signature.slice(0, 20)}...</div>
                      )}
                      {tx.created_at && (
                        <div className="tx-date">{new Date(tx.created_at).toLocaleString()}</div>
                      )}
                    </div>
                  </div>
                ))}
              </div>
            )}
          </div>
        </div>
      )}

      {/* Status Messages */}
      {error && (
        <div className="alert alert-error">
          <span className="alert-icon">⚠️</span>
          <span>{error}</span>
        </div>
      )}
      {success && (
        <div className="alert alert-success">
          <span className="alert-icon">✅</span>
          <span>{success}</span>
        </div>
      )}

      {/* Refresh Button */}
      <button
        onClick={fetchVaultBalance}
        disabled={loading}
        className="btn btn-link refresh-btn"
      >
        🔄 Refresh
      </button>
    </div>
  );
};
