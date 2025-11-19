#!/bin/bash

# Script to copy VaultPanel.css to Linux
# This handles the large CSS file separately

set -e

echo "🎨 Copying VaultPanel.css to Linux..."

LINUX_PROJECT_PATH="$HOME/solana-projects/collateral_vault/frontend"
WINDOWS_PATH="/mnt/c/Users/91934/OneDrive/Desktop/solana-projects/collateral_vault/frontend"

# Check source
if [ -f "$WINDOWS_PATH/src/components/VaultPanel.css" ]; then
    SOURCE="$WINDOWS_PATH/src/components/VaultPanel.css"
elif [ -f "$LINUX_PROJECT_PATH/src/components/VaultPanel.css" ]; then
    SOURCE="$LINUX_PROJECT_PATH/src/components/VaultPanel.css"
else
    echo "❌ VaultPanel.css not found. Creating from template..."
    SOURCE=""
fi

mkdir -p "$LINUX_PROJECT_PATH/src/components"

if [ -n "$SOURCE" ] && [ -f "$SOURCE" ]; then
    cp "$SOURCE" "$LINUX_PROJECT_PATH/src/components/VaultPanel.css"
    echo "✅ Copied VaultPanel.css"
else
    # Create minimal CSS if file doesn't exist
    echo "Creating VaultPanel.css from template..."
    cat > "$LINUX_PROJECT_PATH/src/components/VaultPanel.css" << 'CSS_EOF'
/* Modern Vault Panel Styles - Please copy full CSS from Windows */
.vault-panel {
  max-width: 1200px;
  margin: 20px auto;
  padding: 0;
  font-family: 'Inter', -apple-system, BlinkMacSystemFont, 'Segoe UI', sans-serif;
}
CSS_EOF
    echo "⚠️  Created minimal CSS. Please copy full VaultPanel.css from Windows manually."
fi

echo "✅ Done!"



