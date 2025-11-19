-- Clean up bad vault entries with empty vault_ata_pubkey
-- Run this before rebuilding backend

-- First, check what we're about to delete
SELECT 
    id, 
    owner_pubkey, 
    vault_pubkey, 
    vault_ata_pubkey,
    total_balance,
    created_at
FROM vaults 
WHERE vault_ata_pubkey = '' OR vault_ata_pubkey IS NULL;

-- If the above shows entries you want to keep, DON'T run the DELETE below
-- Instead, manually update those entries with proper vault_ata_pubkey values

-- Delete entries with empty vault_ata_pubkey
-- WARNING: This will delete vaults! Only run if these are test/bad entries
DELETE FROM vaults WHERE vault_ata_pubkey = '' OR vault_ata_pubkey IS NULL;

-- Verify cleanup
SELECT COUNT(*) as total_vaults FROM vaults;
SELECT COUNT(*) as bad_vaults FROM vaults WHERE vault_ata_pubkey = '' OR vault_ata_pubkey IS NULL;
-- bad_vaults should be 0



