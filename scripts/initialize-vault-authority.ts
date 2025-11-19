import * as anchor from "@coral-xyz/anchor";
import { Program } from "@coral-xyz/anchor";
import { PublicKey, SystemProgram, Keypair } from "@solana/web3.js";
import { readFileSync } from "fs";
import { join } from "path";
import idl from "../../target/idl/collateral_vault.json";

// ============================================
// CONFIGURATION - UPDATE THESE VALUES
// ============================================

const PROGRAM_ID = new PublicKey("DyrTSLcBo1UkUo62ahHva8z5WrYiBxVY51SqHf13L7hV");
const RPC_URL = "https://api.devnet.solana.com";
const WALLET_PATH = join(process.cwd(), "deploy-wallet.json");

// Authorized programs that can lock/unlock collateral via CPI
// Add your perpetual futures program, liquidation program, etc.
const AUTHORIZED_PROGRAMS: PublicKey[] = [
  // Example: Replace with your actual program IDs
  // new PublicKey("YourPerpetualFuturesProgramId"),
  // new PublicKey("YourLiquidationProgramId"),
  // new PublicKey("YourOtherAuthorizedProgramId"),
];

// ============================================
// INITIALIZATION SCRIPT
// ============================================

async function main() {
  console.log("🔧 Initializing Vault Authority...");
  console.log("");

  // Validate configuration
  if (AUTHORIZED_PROGRAMS.length === 0) {
    console.warn("⚠️  WARNING: No authorized programs specified!");
    console.warn("   The vault authority will be initialized with an empty list.");
    console.warn("   You can add programs later (requires program upgrade).");
    console.log("");
  }

  // Load wallet
  let walletKeypair: Keypair;
  try {
    const walletData = JSON.parse(readFileSync(WALLET_PATH, "utf-8"));
    walletKeypair = Keypair.fromSecretKey(Buffer.from(walletData));
  } catch (error) {
    console.error("❌ Error loading wallet:", error);
    console.error(`   Make sure ${WALLET_PATH} exists and is valid.`);
    process.exit(1);
  }

  // Setup provider
  const connection = new anchor.web3.Connection(RPC_URL, "confirmed");
  const wallet = new anchor.Wallet(walletKeypair);
  const provider = new anchor.AnchorProvider(connection, wallet, {
    commitment: "confirmed",
  });
  anchor.setProvider(provider);

  // Load program
  const program = new Program(idl as any, PROGRAM_ID, provider);

  // Derive VaultAuthority PDA
  const [vaultAuthPda] = PublicKey.findProgramAddressSync(
    [Buffer.from("vault-auth")],
    PROGRAM_ID
  );

  console.log("📝 Configuration:");
  console.log("   Program ID:", PROGRAM_ID.toBase58());
  console.log("   RPC URL:", RPC_URL);
  console.log("   Admin (Upgrade Authority):", wallet.publicKey.toBase58());
  console.log("   Vault Authority PDA:", vaultAuthPda.toBase58());
  console.log("   Authorized Programs:", AUTHORIZED_PROGRAMS.length);
  AUTHORIZED_PROGRAMS.forEach((p, i) => {
    console.log(`     ${i + 1}. ${p.toBase58()}`);
  });
  console.log("");

  // Check if already initialized
  try {
    const vaultAuth = await program.account.vaultAuthority.fetch(vaultAuthPda);
    console.log("⚠️  Vault Authority already initialized!");
    console.log("");
    console.log("Current authorized programs:", vaultAuth.authorizedPrograms.length);
    vaultAuth.authorizedPrograms.forEach((p: PublicKey, i: number) => {
      console.log(`  ${i + 1}. ${p.toBase58()}`);
    });
    console.log("");
    console.log("If you need to update, you'll need to upgrade the program.");
    return;
  } catch (e: any) {
    if (e.message?.includes("Account does not exist")) {
      console.log("📋 Vault Authority not found, initializing...");
    } else {
      console.error("❌ Error checking vault authority:", e);
      throw e;
    }
  }

  // Check balance
  const balance = await connection.getBalance(wallet.publicKey);
  const balanceSOL = balance / anchor.web3.LAMPORTS_PER_SOL;
  console.log(`💰 Wallet balance: ${balanceSOL.toFixed(4)} SOL`);
  
  if (balanceSOL < 0.1) {
    console.warn("⚠️  Low balance! You may need more SOL for transaction fees.");
  }
  console.log("");

  // Initialize
  try {
    console.log("🚀 Sending transaction...");
    const tx = await program.methods
      .initializeVaultAuthority(AUTHORIZED_PROGRAMS)
      .accounts({
        admin: wallet.publicKey,
        vaultAuth: vaultAuthPda,
        systemProgram: SystemProgram.programId,
      })
      .rpc();

    console.log("");
    console.log("✅ Vault Authority initialized successfully!");
    console.log("");
    console.log("📝 Transaction signature:", tx);
    console.log("🔗 View on Explorer:", `https://explorer.solana.com/tx/${tx}?cluster=devnet`);
    console.log("🔗 View Vault Authority:", `https://explorer.solana.com/address/${vaultAuthPda.toBase58()}?cluster=devnet`);
    console.log("");
    console.log("✅ Next steps:");
    console.log("   1. Users can now call initialize_vault()");
    console.log("   2. Users can deposit and withdraw USDT");
    console.log("   3. Authorized programs can lock/unlock collateral");
  } catch (error: any) {
    console.error("");
    console.error("❌ Error initializing vault authority:");
    if (error.logs) {
      error.logs.forEach((log: string) => console.error("   ", log));
    } else {
      console.error("   ", error.message || error);
    }
    throw error;
  }
}

main()
  .then(() => {
    console.log("");
    console.log("✅ Done!");
    process.exit(0);
  })
  .catch((error) => {
    console.error("");
    console.error("❌ Fatal error:", error);
    process.exit(1);
  });




