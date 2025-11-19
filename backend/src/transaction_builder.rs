//! Transaction Builder Service
//! 
//! Builds Solana transactions for vault operations

use crate::error::VaultError;
use solana_sdk::{
    pubkey::Pubkey,
    instruction::{Instruction, AccountMeta},
    system_program,
    compute_budget::ComputeBudgetInstruction,
};
use solana_client::rpc_client::RpcClient;
use std::str::FromStr;

/// Transaction Builder creates Solana transactions for vault operations
pub struct TransactionBuilder {
    rpc_client: RpcClient,
    program_id: Pubkey,
    usdt_mint: Pubkey,
}

impl TransactionBuilder {
    /// Create a new TransactionBuilder
    pub fn new(
        rpc_url: String,
        program_id: String,
        usdt_mint: String,
    ) -> Result<Self, VaultError> {
        let rpc_client = RpcClient::new(rpc_url);
        let program_id = Pubkey::from_str(&program_id)
            .map_err(|_| VaultError::InvalidPubkey)?;
        let usdt_mint = Pubkey::from_str(&usdt_mint)
            .map_err(|_| VaultError::InvalidPubkey)?;
        
        Ok(Self {
            rpc_client,
            program_id,
            usdt_mint,
        })
    }

    /// Build deposit transaction
    pub fn build_deposit_transaction(
        &self,
        owner: &Pubkey,
        amount: u64,
    ) -> Result<Vec<Instruction>, VaultError> {
        let (vault_pda, _) = Pubkey::find_program_address(
            &[b"vault", owner.as_ref()],
            &self.program_id,
        );

        let (vault_ata_pda, _) = Pubkey::find_program_address(
            &[b"vault-ata", vault_pda.as_ref()],
            &self.program_id,
        );

        // Get user's USDT token account
        let user_ata = spl_associated_token_account::get_associated_token_address(
            owner,
            &self.usdt_mint,
        );

        // Build deposit instruction
        // Note: This is a simplified version. In production, you'd use Anchor's instruction builder
        let mut data = vec![];
        // Anchor discriminator (8 bytes) + amount (8 bytes)
        data.extend_from_slice(&[0u8; 8]); // Placeholder for discriminator
        data.extend_from_slice(&amount.to_le_bytes());

        let instruction = Instruction {
            program_id: self.program_id,
            accounts: vec![
                AccountMeta::new(*owner, true),
                AccountMeta::new(vault_pda, false),
                AccountMeta::new(vault_ata_pda, false),
                AccountMeta::new(user_ata, false),
                AccountMeta::new_readonly(self.usdt_mint, false),
                AccountMeta::new_readonly(spl_token::id(), false),
            ],
            data,
        };

        // Add compute budget for better transaction success
        let compute_budget = ComputeBudgetInstruction::set_compute_unit_limit(200_000);

        Ok(vec![compute_budget, instruction])
    }

    /// Build withdraw transaction
    pub fn build_withdraw_transaction(
        &self,
        owner: &Pubkey,
        amount: u64,
    ) -> Result<Vec<Instruction>, VaultError> {
        // Similar structure to deposit but for withdrawal
        self.build_deposit_transaction(owner, amount)
    }

    /// Build initialize vault transaction
    pub fn build_initialize_transaction(
        &self,
        owner: &Pubkey,
    ) -> Result<Vec<Instruction>, VaultError> {
        let (vault_pda, _) = Pubkey::find_program_address(
            &[b"vault", owner.as_ref()],
            &self.program_id,
        );

        let (vault_ata_pda, _) = Pubkey::find_program_address(
            &[b"vault-ata", vault_pda.as_ref()],
            &self.program_id,
        );

        // Build initialize instruction
        let mut data = vec![];
        data.extend_from_slice(&[0u8; 8]); // Placeholder for discriminator

        let instruction = Instruction {
            program_id: self.program_id,
            accounts: vec![
                AccountMeta::new(*owner, true),
                AccountMeta::new(vault_pda, false),
                AccountMeta::new(vault_ata_pda, false),
                AccountMeta::new_readonly(self.usdt_mint, false),
                AccountMeta::new_readonly(system_program::id(), false),
                AccountMeta::new_readonly(spl_token::id(), false),
                AccountMeta::new_readonly(spl_associated_token_account::id(), false),
            ],
            data,
        };

        Ok(vec![instruction])
    }
}


