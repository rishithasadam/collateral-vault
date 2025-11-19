//! CPI Manager Service
//! 
//! Handles cross-program invocations for locking/unlocking collateral

use super::error::VaultError;
use solana_client::rpc_client::RpcClient;
use solana_sdk::{
    pubkey::Pubkey,
    instruction::{Instruction, AccountMeta},
};
use std::str::FromStr;

/// CPI Manager handles cross-program invocations
pub struct CPIManager {
    rpc_client: RpcClient,
    program_id: Pubkey,
}

impl CPIManager {
    /// Create a new CPIManager
    pub fn new(rpc_url: String, program_id: String) -> Result<Self, VaultError> {
        let rpc_client = RpcClient::new(rpc_url);
        let program_id = Pubkey::from_str(&program_id)
            .map_err(|_| VaultError::InvalidPubkey)?;
        
        Ok(Self {
            rpc_client,
            program_id,
        })
    }

    /// Build lock collateral instruction (for use by authorized programs)
    pub fn build_lock_instruction(
        &self,
        owner_pubkey: &str,
        amount: u64,
        caller_program: Pubkey,
    ) -> Result<Instruction, VaultError> {
        let owner = Pubkey::from_str(owner_pubkey)
            .map_err(|_| VaultError::InvalidPubkey)?;
        
        let (vault_pda, _vault_bump) = Pubkey::find_program_address(
            &[b"vault", owner.as_ref()],
            &self.program_id,
        );

        let (vault_auth_pda, _) = Pubkey::find_program_address(
            &[b"vault-auth"],
            &self.program_id,
        );

        // Build instruction data
        let mut data = vec![];
        // Anchor discriminator for lock_collateral (8 bytes)
        // This should match the actual discriminator from your program
        data.extend_from_slice(&[0u8; 8]); // Placeholder
        data.extend_from_slice(&amount.to_le_bytes());

        Ok(Instruction {
            program_id: self.program_id,
            accounts: vec![
                AccountMeta::new_readonly(caller_program, false),
                AccountMeta::new(vault_pda, false),
                AccountMeta::new_readonly(owner, false),
                AccountMeta::new_readonly(vault_auth_pda, false),
            ],
            data,
        })
    }

    /// Build unlock collateral instruction
    pub fn build_unlock_instruction(
        &self,
        owner_pubkey: &str,
        amount: u64,
        caller_program: Pubkey,
    ) -> Result<Instruction, VaultError> {
        // Similar to build_lock_instruction but for unlock
        self.build_lock_instruction(owner_pubkey, amount, caller_program)
    }

    /// Verify caller program is authorized
    pub async fn is_authorized(&self, _caller_program: &Pubkey) -> Result<bool, VaultError> {
        // Fetch VaultAuthority account from on-chain
        let (_vault_auth_pda, _) = Pubkey::find_program_address(
            &[b"vault-auth"],
            &self.program_id,
        );

        // TODO: Fetch and deserialize VaultAuthority account
        // Check if caller_program is in authorized_programs list
        
        Ok(false) // Placeholder
    }
}

