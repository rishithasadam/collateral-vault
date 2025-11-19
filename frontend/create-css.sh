#!/bin/bash
# Create VaultPanel.css file

cd ~/solana-projects/collateral_vault/frontend || exit 1

echo "🎨 Creating VaultPanel.css..."

cat > src/components/VaultPanel.css << 'CSSEOF'
.vault-panel {
  max-width: 800px;
  margin: 20px auto;
  padding: 24px;
  background: #ffffff;
  border-radius: 12px;
  box-shadow: 0 2px 8px rgba(0, 0, 0, 0.1);
}

.vault-panel h2 {
  margin-top: 0;
  color: #1a1a1a;
  font-size: 24px;
  font-weight: 600;
}

.balance-section {
  display: grid;
  grid-template-columns: repeat(auto-fit, minmax(200px, 1fr));
  gap: 16px;
  margin: 24px 0;
}

.balance-card {
  padding: 20px;
  background: linear-gradient(135deg, #667eea 0%, #764ba2 100%);
  border-radius: 8px;
  color: white;
  text-align: center;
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

.balance-value.locked {
  color: #ffd700;
}

.balance-value.available {
  color: #4ade80;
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

.btn-link {
  background: transparent;
  color: #667eea;
  text-decoration: underline;
  padding: 8px 16px;
}

.btn-link:hover:not(:disabled) {
  color: #764ba2;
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
}
CSSEOF

echo "✅ Created VaultPanel.css"
echo "📋 File size: $(wc -c < src/components/VaultPanel.css) bytes"



