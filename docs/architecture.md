# Collateral Vault System Architecture

## System Architecture Diagram

```mermaid
graph TB
    subgraph "Frontend Layer"
        UI[React Frontend<br/>VaultPanel Component]
        Wallet[Solana Wallet<br/>Phantom/Other]
    end

    subgraph "Backend Layer"
        API[Axum REST API<br/>Port 3000]
        DB[(PostgreSQL<br/>Vaults & Transactions)]
    end

    subgraph "Solana Blockchain"
        Program[Anchor Program<br/>Collateral Vault]
        VaultPDA[Vault PDA<br/>Derived from User Pubkey]
        VaultATA[Vault ATA<br/>USDT Token Account]
        UserATA[User ATA<br/>USDT Token Account]
        AuthPDA[Vault Authority PDA<br/>Authorized Programs]
        PerpProgram[Perpetual Futures Program<br/>Authorized CPI Caller]
    end

    subgraph "SPL Token Program"
        TokenProgram[SPL Token Program]
        USDTMint[USDT Mint]
    end

    %% User interactions
    UI -->|1. Connect Wallet| Wallet
    Wallet -->|2. Sign Transactions| Program
    
    %% Frontend to Backend
    UI -->|3. Record Transactions| API
    API -->|4. Store Data| DB
    UI -->|5. Query Balance| API
    API -->|6. Return Data| DB

    %% Frontend to Blockchain
    UI -->|7. Fetch On-chain State| Program
    Program -->|8. Return Vault Data| VaultPDA

    %% Deposit Flow
    Wallet -->|9. Deposit USDT| Program
    Program -->|10. Transfer via CPI| TokenProgram
    TokenProgram -->|11. Move Tokens| UserATA
    TokenProgram -->|12. Move Tokens| VaultATA
    Program -->|13. Update State| VaultPDA
    Program -->|14. Emit Event| UI

    %% Withdraw Flow
    Wallet -->|15. Withdraw USDT| Program
    Program -->|16. Validate Owner| VaultPDA
    Program -->|17. Transfer via CPI| TokenProgram
    TokenProgram -->|18. Move Tokens| VaultATA
    TokenProgram -->|19. Move Tokens| UserATA
    Program -->|20. Update State| VaultPDA

    %% Lock/Unlock Flow (CPI from Perpetual Program)
    PerpProgram -->|21. Lock Collateral| Program
    Program -->|22. Check Authorization| AuthPDA
    AuthPDA -->|23. Verify Program| PerpProgram
    Program -->|24. Update Locked Balance| VaultPDA
    Program -->|25. Emit Lock Event| UI

    PerpProgram -->|26. Unlock Collateral| Program
    Program -->|27. Check Authorization| AuthPDA
    Program -->|28. Update Locked Balance| VaultPDA

    %% Token Mint
    TokenProgram -->|29. Mint/Transfer| USDTMint

    style UI fill:#e1f5ff
    style API fill:#fff4e1
    style DB fill:#e8f5e9
    style Program fill:#f3e5f5
    style VaultPDA fill:#fce4ec
    style TokenProgram fill:#e0f2f1
```

## Component Interactions

### 1. Deposit Flow
```
User → Frontend → Wallet → Anchor Program → SPL Token CPI → Vault ATA
                                                              ↓
                                                         Update Vault PDA
                                                              ↓
                                                         Emit DepositEvent
                                                              ↓
                                                         Backend API → PostgreSQL
```

### 2. Withdraw Flow
```
User → Frontend → Wallet → Anchor Program (validate owner) → SPL Token CPI → User ATA
                                                                      ↓
                                                                 Update Vault PDA
                                                                      ↓
                                                                 Emit WithdrawalEvent
                                                                      ↓
                                                                 Backend API → PostgreSQL
```

### 3. Lock/Unlock Flow (CPI from Perpetual Program)
```
Perpetual Program → Anchor Program (check VaultAuthority) → Update Vault PDA
                                                                    ↓
                                                              Emit LockEvent/UnlockEvent
```

## Data Flow

### On-Chain State
- **Vault PDA**: Stores `total_balance`, `locked_balance`, `owner`, `usdt_mint`, etc.
- **Vault ATA**: Holds actual USDT tokens
- **Vault Authority PDA**: Stores list of authorized programs

### Off-Chain State (PostgreSQL)
- **vaults table**: Mirrors on-chain vault state for fast queries
- **transactions table**: Historical transaction records
- **vault_authority table**: Authorized programs list

## Security Boundaries

1. **Owner Validation**: Only vault owner can withdraw (checked via `has_one = owner`)
2. **CPI Authorization**: Only programs in `VaultAuthority` can lock/unlock
3. **Balance Validation**: Available balance = total_balance - locked_balance
4. **PDA Derivation**: Vault PDA derived from owner pubkey ensures 1:1 mapping




