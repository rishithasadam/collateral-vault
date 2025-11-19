# Collateral Vault System for Perpetual Futures Exchange

A complete Solana-based collateral vault system that enables users to deposit, withdraw, and manage USDT collateral. Authorized programs (like perpetual futures exchanges) can lock/unlock collateral via Cross-Program Invocation (CPI).

## 🏗️ Architecture

The system consists of:

1. **Anchor Program** (Rust): On-chain Solana program with PDA accounts
2. **PostgreSQL Database**: Off-chain vault and transaction tracking
3. **Axum Backend** (Rust): REST API for transaction history
4. **React Frontend** (TypeScript): User interface for vault management

See [architecture diagram](./docs/architecture.md) for detailed system design.

## 📋 Features

- ✅ **PDA-based Vaults**: Each user has a unique vault derived from their pubkey
- ✅ **USDT Deposits/Withdrawals**: Via SPL Token CPI
- ✅ **Collateral Locking**: Authorized programs can lock/unlock via CPI
- ✅ **Balance Tracking**: Total, locked, and available balances
- ✅ **Event Emissions**: DepositEvent, WithdrawalEvent, LockEvent, UnlockEvent
- ✅ **Access Control**: Only owner can withdraw, only authorized programs can lock/unlock
- ✅ **Rent-Exempt Accounts**: All accounts are properly sized

## 🚀 Quick Start

### Prerequisites

- Rust 1.70+
- Node.js 18+
- PostgreSQL 14+
- Solana CLI tools
- Anchor framework 0.29.0

### 1. Anchor Program Setup

```bash
cd collateral_vault

# Install dependencies
anchor build

# Deploy to localnet
anchor deploy

# Run tests
anchor test
```

### 2. Database Setup

```bash
# Create PostgreSQL database
createdb vault_db

# Run schema
psql vault_db < database/schema.sql
```

### 3. Backend Setup

```bash
cd backend

# Create .env file
echo "DATABASE_URL=postgresql://user:password@localhost/vault_db" > .env

# Run migrations (if using sqlx migrate)
# sqlx migrate run

# Start server
cargo run
```

The API will be available at `http://localhost:3000`

### 4. Frontend Setup

```bash
cd frontend

# Install dependencies
npm install

# Create .env file
cat > .env << EOF
VITE_RPC_URL=http://localhost:8899
VITE_PROGRAM_ID=9oujTx4zxKF79tbY8WSVAxcgTCyDe9vk654sofdFivak
VITE_USDT_MINT=EPjFWdd5AufqSSqeM2qN1xzybapC8G4wEGGkZwyTDt1v
VITE_API_URL=http://localhost:3000
EOF

# Start dev server
npm run dev
```

## 📚 API Endpoints

### GET /vault/balance/:owner_pubkey

Get vault balance for a user.

**Response:**
```json
{
  "success": true,
  "data": {
    "owner_pubkey": "ABC123...",
    "vault_pubkey": "XYZ789...",
    "total_balance": 1000000000,
    "locked_balance": 500000000,
    "available_balance": 500000000,
    "total_deposited": 2000000000,
    "total_withdrawn": 1000000000,
    "created_at": "2024-01-01T00:00:00Z",
    "updated_at": "2024-01-01T00:00:00Z"
  },
  "error": null
}
```

### POST /vault/deposit

Record a deposit transaction.

**Request:**
```json
{
  "owner_pubkey": "ABC123...",
  "amount": 1000000000,
  "signature": "5j7s8...",
  "slot": 123456,
  "block_time": "2024-01-01T00:00:00Z"
}
```

### POST /vault/withdraw

Record a withdrawal transaction.

**Request:**
```json
{
  "owner_pubkey": "ABC123...",
  "amount": 500000000,
  "signature": "9k8l7...",
  "slot": 123457,
  "block_time": "2024-01-01T00:00:00Z"
}
```

## 🔐 Security

See [Security Analysis](./docs/security-analysis.md) for comprehensive threat model and security recommendations.

**Key Security Features:**
- Owner validation on withdrawals (`has_one = owner`)
- CPI authorization checks via `VaultAuthority`
- Integer overflow protection (checked arithmetic)
- Balance validation before operations
- PDA derivation ensures 1:1 user-vault mapping

## 📖 Program Instructions

### initialize_vault_authority

Initialize the global vault authority account (admin only).

```rust
pub fn initialize_vault_authority(
    ctx: Context<InitializeVaultAuthority>,
    authorized_programs: Vec<Pubkey>,
) -> Result<()>
```

### initialize_vault

Initialize a user's vault (creates PDA account).

```rust
pub fn initialize_vault(ctx: Context<InitializeVault>) -> Result<()>
```

### deposit

Deposit USDT to vault.

```rust
pub fn deposit(ctx: Context<Deposit>, amount: u64) -> Result<()>
```

### withdraw

Withdraw USDT from vault (owner only).

```rust
pub fn withdraw(ctx: Context<Withdraw>, amount: u64) -> Result<()>
```

### lock_collateral

Lock collateral (CPI from authorized program).

```rust
pub fn lock_collateral(ctx: Context<LockCollateral>, amount: u64) -> Result<()>
```

### unlock_collateral

Unlock collateral (CPI from authorized program).

```rust
pub fn unlock_collateral(ctx: Context<UnlockCollateral>, amount: u64) -> Result<()>
```

## 📊 Account Structures

### CollateralVault

```rust
pub struct CollateralVault {
    pub owner: Pubkey,              // 32 bytes
    pub usdt_mint: Pubkey,          // 32 bytes
    pub vault_ata: Pubkey,          // 32 bytes
    pub total_balance: u64,         // 8 bytes
    pub locked_balance: u64,        // 8 bytes
    pub total_deposited: u64,      // 8 bytes
    pub total_withdrawn: u64,      // 8 bytes
    pub created_at: i64,            // 8 bytes
    pub bump: u8,                   // 1 byte
    pub vault_ata_bump: u8,         // 1 byte
}
// Total: 146 bytes (rent-exempt)
```

### VaultAuthority

```rust
pub struct VaultAuthority {
    pub authorized_programs: Vec<Pubkey>,  // Variable length
    pub bump: u8,                          // 1 byte
}
```

## 🧪 Testing

### Anchor Tests

```bash
anchor test
```

### Backend Tests

```bash
cd backend
cargo test
```

### Frontend Tests

```bash
cd frontend
npm test
```

## 📝 Error Codes

| Code | Name | Description |
|------|------|-------------|
| 6000 | InvalidAmount | Amount must be greater than 0 |
| 6001 | InsufficientAvailable | Not enough available balance |
| 6002 | InsufficientLocked | Not enough locked balance |
| 6003 | UnauthorizedCpi | CPI caller not authorized |
| 6004 | MathOverflow | Integer overflow/underflow |

## 🔄 Events

### DepositEvent
```rust
pub struct DepositEvent {
    pub owner: Pubkey,
    pub amount: u64,
    pub total_balance: u64,
    pub timestamp: i64,
}
```

### WithdrawalEvent
```rust
pub struct WithdrawalEvent {
    pub owner: Pubkey,
    pub amount: u64,
    pub new_balance: u64,
    pub timestamp: i64,
}
```

### LockEvent
```rust
pub struct LockEvent {
    pub owner: Pubkey,
    pub amount: u64,
    pub locked: u64,
    pub timestamp: i64,
}
```

### UnlockEvent
```rust
pub struct UnlockEvent {
    pub owner: Pubkey,
    pub amount: u64,
    pub locked: u64,
    pub timestamp: i64,
}
```

## 🛠️ Development

### Project Structure

```
collateral_vault/
├── programs/
│   └── collateral_vault/
│       └── src/
│           └── lib.rs          # Anchor program
├── backend/
│   └── src/
│       ├── main.rs            # Axum server
│       ├── types.rs           # Shared types
│       └── error.rs           # Error types
├── frontend/
│   └── src/
│       ├── components/
│       │   ├── VaultPanel.tsx # Main vault UI
│       │   └── WalletButton.tsx
│       └── solana.ts          # Solana utilities
├── database/
│   └── schema.sql             # PostgreSQL schema
└── docs/
    ├── architecture.md        # System architecture
    └── security-analysis.md   # Security documentation
```

### Adding New Features

1. **On-chain**: Modify `programs/collateral_vault/src/lib.rs`
2. **Backend**: Add endpoints in `backend/src/main.rs`
3. **Frontend**: Update components in `frontend/src/components/`

## 📄 License

MIT License - see LICENSE file for details

## 🤝 Contributing

1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Add tests
5. Submit a pull request

## 📞 Support

For issues and questions, please open an issue on GitHub.

## 🔗 Related Documentation

- [Solana Documentation](https://docs.solana.com/)
- [Anchor Documentation](https://www.anchor-lang.com/)
- [SPL Token Documentation](https://spl.solana.com/token)




