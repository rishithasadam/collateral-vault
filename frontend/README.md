# Collateral Vault Frontend

React frontend for the Solana Collateral Vault system.

## Setup

1. **Install dependencies:**
   ```bash
   npm install
   ```

2. **Create `.env` file:**
   ```bash
   # On Linux/Mac
   ./setup-env.sh
   
   # Or manually create .env with:
   VITE_API_URL=http://localhost:3000
   VITE_RPC_URL=https://api.devnet.solana.com
   VITE_PROGRAM_ID=DyrTSLcBo1UkUo62ahHva8z5WrYiBxVY51SqHf13L7hV
   VITE_USDT_MINT=EPjFWdd5AufqSSqeM2qN1xzybapC8G4wEGGkZwyTDt1v
   ```

3. **Ensure IDL file exists:**
   ```bash
   # Copy from Anchor build
   cp ../target/idl/collateral_vault.json src/idl/collateral_vault.json
   ```

4. **Start development server:**
   ```bash
   npm run dev
   ```

## Features

- ✅ Connect Solana wallet (Phantom)
- ✅ Initialize vault via backend API
- ✅ View vault balance (from backend)
- ✅ Deposit USDT (on-chain + backend recording)
- ✅ Withdraw USDT (on-chain + backend recording)
- ✅ View transaction history
- ✅ Real-time balance updates

## Backend Connection

The frontend connects to the backend API at `http://localhost:3000` by default. Make sure the backend is running before using the frontend.

## Environment Variables

- `VITE_API_URL`: Backend API URL (default: http://localhost:3000)
- `VITE_RPC_URL`: Solana RPC endpoint (default: https://api.devnet.solana.com)
- `VITE_PROGRAM_ID`: Deployed program ID
- `VITE_USDT_MINT`: USDT mint address



