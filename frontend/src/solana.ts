import { AnchorProvider, Program } from "@coral-xyz/anchor";
import { Connection, PublicKey } from "@solana/web3.js";
import idl from "./idl/collateral_vault.json";

export const RPC_URL = import.meta.env.VITE_RPC_URL || "https://api.devnet.solana.com";

// Safe environment variable parsing with fallbacks
const PROGRAM_ID_STR = import.meta.env.VITE_PROGRAM_ID || "DyrTSLcBo1UkUo62ahHva8z5WrYiBxVY51SqHf13L7hV";
const USDT_MINT_STR = import.meta.env.VITE_USDT_MINT || "EPjFWdd5AufqSSqeM2qN1xzybapC8G4wEGGkZwyTDt1v";

export const PROGRAM_ID = new PublicKey(PROGRAM_ID_STR);
export const USDT_MINT = new PublicKey(USDT_MINT_STR);

export function getAnchorProgram(wallet: any) {
  const connection = new Connection(RPC_URL, "confirmed");
  const provider = new AnchorProvider(connection, wallet as any, { commitment: "confirmed" });
  return new Program(idl as any, PROGRAM_ID, provider);
}
