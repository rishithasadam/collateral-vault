use anchor_lang::prelude::*;
use anchor_lang::solana_program::clock::Clock;
use anchor_spl::token::{self, Mint, Token, TokenAccount, Transfer};

declare_id!("9oujTx4zxKF79tbY8WSVAxcgTCyDe9vk654sofdFivak");

#[program]
pub mod collateral_vault {
    use super::*;

    /// Initialize the global vault authority account that tracks authorized programs
    /// This should be called once by the admin to set up the system
    pub fn initialize_vault_authority(
        ctx: Context<InitializeVaultAuthority>,
        authorized_programs: Vec<Pubkey>,
    ) -> Result<()> {
        let vault_auth = &mut ctx.accounts.vault_auth;
        vault_auth.authorized_programs = authorized_programs;
        vault_auth.bump = ctx.bumps.vault_auth;

        emit!(VaultAuthorityInitialized {
            authorized_programs: vault_auth.authorized_programs.clone(),
            timestamp: Clock::get()?.unix_timestamp,
        });

        Ok(())
    }

    /// Initialize a user's collateral vault (PDA derived from user pubkey)
    pub fn initialize_vault(ctx: Context<InitializeVault>) -> Result<()> {
        let vault = &mut ctx.accounts.vault;
        let now = Clock::get()?.unix_timestamp;

        vault.owner = ctx.accounts.owner.key();
        vault.usdt_mint = ctx.accounts.usdt_mint.key();
        vault.vault_ata = ctx.accounts.vault_ata.key();
        vault.total_balance = 0;
        vault.locked_balance = 0;
        vault.total_deposited = 0;
        vault.total_withdrawn = 0;
        vault.created_at = now;
        vault.bump = ctx.bumps.vault;
        vault.vault_ata_bump = ctx.bumps.vault_ata;

        emit!(VaultInitialized {
            owner: vault.owner,
            vault: vault.key(),
            vault_ata: vault.vault_ata,
            timestamp: now,
        });

        Ok(())
    }

    pub fn deposit(ctx: Context<Deposit>, amount: u64) -> Result<()> {
        require!(amount > 0, VaultError::InvalidAmount);

        // Transfer USDT: user → vault
        token::transfer(
            CpiContext::new(
                ctx.accounts.token_program.to_account_info(),
                Transfer {
                    from: ctx.accounts.owner_ata.to_account_info(),
                    to: ctx.accounts.vault_ata.to_account_info(),
                    authority: ctx.accounts.owner.to_account_info(),
                },
            ),
            amount,
        )?;

        // Update state
        let vault = &mut ctx.accounts.vault;
        vault.total_balance = vault
            .total_balance
            .checked_add(amount)
            .ok_or_else(|| error!(VaultError::MathOverflow))?;
        vault.total_deposited = vault
            .total_deposited
            .checked_add(amount)
            .ok_or_else(|| error!(VaultError::MathOverflow))?;

        emit!(DepositEvent {
            owner: vault.owner,
            amount,
            total_balance: vault.total_balance,
            timestamp: Clock::get()?.unix_timestamp,
        });

        Ok(())
    }

    // Only owner can withdraw; ensure available >= amount; PDA signs (vault authority)
    pub fn withdraw(ctx: Context<Withdraw>, amount: u64) -> Result<()> {
        require!(amount > 0, VaultError::InvalidAmount);
        let vault = &mut ctx.accounts.vault;

        let avail = vault
            .total_balance
            .checked_sub(vault.locked_balance)
            .ok_or_else(|| error!(VaultError::MathOverflow))?;
        require!(avail >= amount, VaultError::InsufficientAvailable);

        // signer seeds for vault PDA
        let seeds: &[&[u8]] = &[b"vault", vault.owner.as_ref(), &[vault.bump]];
        token::transfer(
            CpiContext::new_with_signer(
                ctx.accounts.token_program.to_account_info(),
                Transfer {
                    from: ctx.accounts.vault_ata.to_account_info(),
                    to: ctx.accounts.owner_ata.to_account_info(),
                    authority: vault.to_account_info(),
                },
                &[seeds],
            ),
            amount,
        )?;

        vault.total_balance = vault
            .total_balance
            .checked_sub(amount)
            .ok_or_else(|| error!(VaultError::MathOverflow))?;
        vault.total_withdrawn = vault
            .total_withdrawn
            .checked_add(amount)
            .ok_or_else(|| error!(VaultError::MathOverflow))?;

        emit!(WithdrawalEvent {
            owner: vault.owner,
            amount,
            new_balance: vault.total_balance,
            timestamp: Clock::get()?.unix_timestamp,
        });
        Ok(())
    }

    // Called by authorized program (position manager) to lock margin
    pub fn lock_collateral(ctx: Context<LockCollateral>, amount: u64) -> Result<()> {
        require!(amount > 0, VaultError::InvalidAmount);
        let vault = &mut ctx.accounts.vault;
        require!(
            ctx.accounts
                .vault_auth
                .is_authorized(&ctx.accounts.caller_program.key()),
            VaultError::UnauthorizedCpi
        );

        let avail = vault
            .total_balance
            .checked_sub(vault.locked_balance)
            .ok_or_else(|| error!(VaultError::MathOverflow))?;
        require!(avail >= amount, VaultError::InsufficientAvailable);

        vault.locked_balance = vault
            .locked_balance
            .checked_add(amount)
            .ok_or_else(|| error!(VaultError::MathOverflow))?;

        emit!(LockEvent {
            owner: vault.owner,
            amount,
            locked: vault.locked_balance,
            timestamp: Clock::get()?.unix_timestamp,
        });
        Ok(())
    }

    // Called by authorized program to release margin
    pub fn unlock_collateral(ctx: Context<UnlockCollateral>, amount: u64) -> Result<()> {
        require!(amount > 0, VaultError::InvalidAmount);
        let vault = &mut ctx.accounts.vault;
        require!(
            ctx.accounts
                .vault_auth
                .is_authorized(&ctx.accounts.caller_program.key()),
            VaultError::UnauthorizedCpi
        );

        require!(vault.locked_balance >= amount, VaultError::InsufficientLocked);
        vault.locked_balance = vault
            .locked_balance
            .checked_sub(amount)
            .ok_or_else(|| error!(VaultError::MathOverflow))?;

        emit!(UnlockEvent {
            owner: vault.owner,
            amount,
            locked: vault.locked_balance,
            timestamp: Clock::get()?.unix_timestamp,
        });
        Ok(())
    }

    // Internal settlement/liquidation transfer between two vaults (authorized only)
    pub fn transfer_collateral(ctx: Context<TransferCollateral>, amount: u64) -> Result<()> {
        require!(amount > 0, VaultError::InvalidAmount);
        let src = &mut ctx.accounts.src_vault;
        let dst = &mut ctx.accounts.dst_vault;

        require!(
            ctx.accounts
                .vault_auth
                .is_authorized(&ctx.accounts.caller_program.key()),
            VaultError::UnauthorizedCpi
        );

        let src_avail = src
            .total_balance
            .checked_sub(src.locked_balance)
            .ok_or_else(|| error!(VaultError::MathOverflow))?;
        require!(src_avail >= amount, VaultError::InsufficientAvailable);

        // PDA sign for transfer out of src vault_ata
        let src_seeds: &[&[u8]] = &[b"vault", src.owner.as_ref(), &[src.bump]];
        token::transfer(
            CpiContext::new_with_signer(
                ctx.accounts.token_program.to_account_info(),
                Transfer {
                    from: ctx.accounts.src_vault_ata.to_account_info(),
                    to: ctx.accounts.dst_vault_ata.to_account_info(),
                    authority: src.to_account_info(),
                },
                &[src_seeds],
            ),
            amount,
        )?;

        src.total_balance = src
            .total_balance
            .checked_sub(amount)
            .ok_or_else(|| error!(VaultError::MathOverflow))?;
        dst.total_balance = dst
            .total_balance
            .checked_add(amount)
            .ok_or_else(|| error!(VaultError::MathOverflow))?;

        emit!(TransferEvent {
            from: src.owner,
            to: dst.owner,
            amount,
            timestamp: Clock::get()?.unix_timestamp,
        });
        Ok(())
    }
}

/* =========================
        ACCOUNTS
   ========================= */

#[account]
pub struct CollateralVault {
    pub owner: Pubkey,
    pub usdt_mint: Pubkey,
    pub vault_ata: Pubkey,
    pub total_balance: u64,
    pub locked_balance: u64,
    pub total_deposited: u64,
    pub total_withdrawn: u64,
    pub created_at: i64,
    pub bump: u8,
    pub vault_ata_bump: u8,
}

impl CollateralVault {
    // 8 (disc) + 32*3 (pubkeys) + 8*4 (u64s) + 8 (i64) + 1 + 1 = 8 + 96 + 32 + 8 + 2 = 146
    pub const LEN: usize = 8 + 32 * 3 + 8 * 4 + 8 + 1 + 1;
}

#[account]
pub struct VaultAuthority {
    pub authorized_programs: Vec<Pubkey>,
    pub bump: u8,
}

impl VaultAuthority {
    /// Calculate the space needed for VaultAuthority account
    /// 8 (discriminator) + 4 (Vec length) + 32 * N (Pubkeys) + 1 (bump)
    pub fn space_for(authorized_count: usize) -> usize {
        8 + 4 + (32 * authorized_count) + 1
    }

    /// Check if a program is authorized to perform CPI calls
    pub fn is_authorized(&self, prog: &Pubkey) -> bool {
        self.authorized_programs.iter().any(|p| p == prog)
    }
}

/* =========================
        CONTEXTS
   ========================= */

#[derive(Accounts)]
pub struct InitializeVaultAuthority<'info> {
    #[account(mut)]
    pub admin: Signer<'info>,

    #[account(
        init,
        payer = admin,
        seeds = [b"vault-auth"],
        bump,
        space = VaultAuthority::space_for(10), // Pre-allocate space for up to 10 authorized programs
    )]
    pub vault_auth: Account<'info, VaultAuthority>,

    pub system_program: Program<'info, System>,
}

#[derive(Accounts)]
pub struct InitializeVault<'info> {
    #[account(mut)]
    pub owner: Signer<'info>,

    #[account(
        init,
        payer = owner,
        seeds = [b"vault", owner.key().as_ref()],
        bump,
        space = CollateralVault::LEN,
    )]
    pub vault: Account<'info, CollateralVault>,

    #[account(
        init,
        payer = owner,
        seeds = [b"vault-ata", vault.key().as_ref()],
        bump,
        token::mint = usdt_mint,
        token::authority = vault,
    )]
    pub vault_ata: Account<'info, TokenAccount>,

    /// USDT SPL Token Mint
    pub usdt_mint: Account<'info, Mint>,

    pub system_program: Program<'info, System>,
    pub token_program: Program<'info, Token>,
    pub rent: Sysvar<'info, Rent>,
}

#[derive(Accounts)]
pub struct Deposit<'info> {
    #[account(mut)]
    pub owner: Signer<'info>,

    #[account(
        mut,
        seeds = [b"vault", owner.key().as_ref()],
        bump = vault.bump,
        has_one = owner,
        has_one = usdt_mint,
    )]
    pub vault: Account<'info, CollateralVault>,

    #[account(
        mut,
        seeds = [b"vault-ata", vault.key().as_ref()],
        bump = vault.vault_ata_bump,
        token::mint = usdt_mint,
        token::authority = vault,
    )]
    pub vault_ata: Account<'info, TokenAccount>,

    #[account(mut, token::mint = usdt_mint, token::authority = owner)]
    pub owner_ata: Account<'info, TokenAccount>,

    pub usdt_mint: Account<'info, Mint>,
    pub token_program: Program<'info, Token>,
}

#[derive(Accounts)]
pub struct Withdraw<'info> {
    #[account(mut)]
    pub owner: Signer<'info>,

    #[account(
        mut,
        seeds = [b"vault", owner.key().as_ref()],
        bump = vault.bump,
        has_one = owner,
        has_one = usdt_mint,
    )]
    pub vault: Account<'info, CollateralVault>,

    #[account(
        mut,
        seeds = [b"vault-ata", vault.key().as_ref()],
        bump = vault.vault_ata_bump,
        token::mint = usdt_mint,
        token::authority = vault,
    )]
    pub vault_ata: Account<'info, TokenAccount>,

    #[account(mut, token::mint = usdt_mint, token::authority = owner)]
    pub owner_ata: Account<'info, TokenAccount>,

    pub usdt_mint: Account<'info, Mint>,
    pub token_program: Program<'info, Token>,
}

#[derive(Accounts)]
pub struct LockCollateral<'info> {
    /// CHECK: program expected to be authorized in VaultAuthority
    pub caller_program: UncheckedAccount<'info>,

    #[account(
        mut,
        seeds = [b"vault", owner.key().as_ref()],
        bump = vault.bump,
        has_one = owner,
        has_one = usdt_mint,
    )]
    pub vault: Account<'info, CollateralVault>,

    /// CHECK: only used for seeds; not read
    pub owner: UncheckedAccount<'info>,

    pub usdt_mint: Account<'info, Mint>,

    #[account(seeds = [b"vault-auth"], bump = vault_auth.bump)]
    pub vault_auth: Account<'info, VaultAuthority>,
}

#[derive(Accounts)]
pub struct UnlockCollateral<'info> {
    /// CHECK:
    pub caller_program: UncheckedAccount<'info>,

    #[account(
        mut,
        seeds = [b"vault", owner.key().as_ref()],
        bump = vault.bump,
        has_one = owner,
        has_one = usdt_mint,
    )]
    pub vault: Account<'info, CollateralVault>,

    /// CHECK:
    pub owner: UncheckedAccount<'info>,
    pub usdt_mint: Account<'info, Mint>,

    #[account(seeds = [b"vault-auth"], bump = vault_auth.bump)]
    pub vault_auth: Account<'info, VaultAuthority>,
}

#[derive(Accounts)]
pub struct TransferCollateral<'info> {
    /// CHECK:
    pub caller_program: UncheckedAccount<'info>,

    #[account(mut, seeds = [b"vault", src_owner.key().as_ref()], bump = src_vault.bump)]
    pub src_vault: Account<'info, CollateralVault>,
    #[account(mut, seeds = [b"vault", dst_owner.key().as_ref()], bump = dst_vault.bump)]
    pub dst_vault: Account<'info, CollateralVault>,

    /// CHECK:
    pub src_owner: UncheckedAccount<'info>,
    /// CHECK:
    pub dst_owner: UncheckedAccount<'info>,

    #[account(mut, seeds = [b"vault-ata", src_vault.key().as_ref()], bump = src_vault.vault_ata_bump)]
    pub src_vault_ata: Account<'info, TokenAccount>,
    #[account(mut, seeds = [b"vault-ata", dst_vault.key().as_ref()], bump = dst_vault.vault_ata_bump)]
    pub dst_vault_ata: Account<'info, TokenAccount>,

    pub usdt_mint: Account<'info, Mint>,
    pub token_program: Program<'info, Token>,

    #[account(seeds = [b"vault-auth"], bump = vault_auth.bump)]
    pub vault_auth: Account<'info, VaultAuthority>,
}

/* =========================
        EVENTS & ERRORS
   ========================= */

#[event]
pub struct VaultAuthorityInitialized {
    pub authorized_programs: Vec<Pubkey>,
    pub timestamp: i64,
}

#[event]
pub struct VaultInitialized {
    pub owner: Pubkey,
    pub vault: Pubkey,
    pub vault_ata: Pubkey,
    pub timestamp: i64,
}

#[event]
pub struct DepositEvent {
    pub owner: Pubkey,
    pub amount: u64,
    pub total_balance: u64,
    pub timestamp: i64,
}

#[event]
pub struct WithdrawalEvent {
    pub owner: Pubkey,
    pub amount: u64,
    pub new_balance: u64,
    pub timestamp: i64,
}

#[event]
pub struct LockEvent {
    pub owner: Pubkey,
    pub amount: u64,
    pub locked: u64,
    pub timestamp: i64,
}

#[event]
pub struct UnlockEvent {
    pub owner: Pubkey,
    pub amount: u64,
    pub locked: u64,
    pub timestamp: i64,
}

#[event]
pub struct TransferEvent {
    pub from: Pubkey,
    pub to: Pubkey,
    pub amount: u64,
    pub timestamp: i64,
}

#[error_code]
pub enum VaultError {
    #[msg("Invalid amount")]
    InvalidAmount,
    #[msg("Insufficient available balance")]
    InsufficientAvailable,
    #[msg("Insufficient locked balance")]
    InsufficientLocked,
    #[msg("Unauthorized CPI caller")]
    UnauthorizedCpi,
    #[msg("Math overflow/underflow")]
    MathOverflow,
}
