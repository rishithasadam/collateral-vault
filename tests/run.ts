import * as fs from "fs";
import anchor from "@coral-xyz/anchor";
const { Program } = anchor;
import { PublicKey, SystemProgram, Connection } from "@solana/web3.js";
import { getAssociatedTokenAddressSync, TOKEN_PROGRAM_ID } from "@solana/spl-token";

async function main() {
  // --- env checks ---
  const PROGRAM_ID_STR = process.env.PROGRAM_ID;
  const USDT_MINT_STR = process.env.USDT_MINT;
  const PROVIDER_URL = process.env.ANCHOR_PROVIDER_URL ?? "http://127.0.0.1:8899";
  const WALLET_PATH = process.env.ANCHOR_WALLET ?? `${process.env.HOME}/.config/solana/id.json`;

  // quick fail with helpful message if missing
  if (!PROGRAM_ID_STR) throw new Error("Missing env: PROGRAM_ID");
  if (!USDT_MINT_STR) throw new Error("Missing env: USDT_MINT");
  if (!fs.existsSync(WALLET_PATH)) throw new Error(`Wallet file not found at ${WALLET_PATH}`);

  // load wallet from keypair json
  const raw = fs.readFileSync(WALLET_PATH, "utf8");
  const secret = Uint8Array.from(JSON.parse(raw));
  const keypair = anchor.web3.Keypair.fromSecretKey(secret);

  // provider
  const connection = new Connection(PROVIDER_URL, "confirmed");
  const wallet = new anchor.Wallet(keypair);
  const provider = new anchor.AnchorProvider(connection, wallet, { commitment: "confirmed" });
  anchor.setProvider(provider);

  // debug prints to catch undefined values
  console.log("ENV VALUES:");
  console.log("  PROGRAM_ID_STR:", PROGRAM_ID_STR);
  console.log("  USDT_MINT_STR :", USDT_MINT_STR);
  console.log("  PROVIDER_URL  :", PROVIDER_URL);
  console.log("  WALLET_PATH   :", WALLET_PATH);
  console.log("  wallet.pubkey :", wallet.publicKey.toBase58());

  // parse PublicKey values safely
  let PROGRAM_ID: PublicKey;
  let USDT_MINT: PublicKey;
  try {
    PROGRAM_ID = new PublicKey(PROGRAM_ID_STR);
    USDT_MINT = new PublicKey(USDT_MINT_STR);
  } catch (e) {
    console.error("Invalid program or mint pubkey:", e);
    throw e;
  }

  // load IDL (must exist: run `anchor build` or we created a minimal IDL file)
  const idlPath = "target/idl/collateral_vault.json";
  if (!fs.existsSync(idlPath)) throw new Error("IDL not found. Run `anchor build` or ensure target/idl/collateral_vault.json exists.");
  const idl = JSON.parse(fs.readFileSync(idlPath, "utf8"));

  console.log("Parsed IDL name:", idl.name ?? "(no name field)");

  // Create Program instance using the any-cast to avoid TS overload mismatch.
  const ProgramAny: any = (Program as unknown) as any;
const program = new ProgramAny(idl as any, PROGRAM_ID.toBase58(), provider);

  // debug print PDAs used by the runner
  const [vaultPda] = PublicKey.findProgramAddressSync(
    [Buffer.from("vault"), wallet.publicKey.toBuffer()],
    PROGRAM_ID
  );
  const [vaultAtaPda] = PublicKey.findProgramAddressSync(
    [Buffer.from("vault-ata"), vaultPda.toBuffer()],
    PROGRAM_ID
  );
  const ownerAta = getAssociatedTokenAddressSync(USDT_MINT, wallet.publicKey);

  console.log("PROGRAM_ID:", PROGRAM_ID.toBase58());
  console.log("USDT_MINT :", USDT_MINT.toBase58());
  console.log("owner     :", wallet.publicKey.toBase58());
  console.log("vault     :", vaultPda.toBase58());
  console.log("vault_ata :", vaultAtaPda.toBase58());
  console.log("owner_ata :", ownerAta.toBase58());

  // ... rest of your runner (initialize, deposit, withdraw) follows exactly as before ...
  // keep your existing code here for initializeVault, deposit, withdraw calls
}

main().catch((err) => {
  console.error("Runner error:");
  console.error(err);
  process.exit(1);
});
