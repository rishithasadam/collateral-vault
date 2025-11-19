#!/bin/bash
# Setup script for frontend environment

cat > .env << 'EOF'
# Frontend Environment Variables
VITE_API_URL=http://localhost:3000
VITE_RPC_URL=https://api.devnet.solana.com
VITE_PROGRAM_ID=DyrTSLcBo1UkUo62ahHva8z5WrYiBxVY51SqHf13L7hV
VITE_USDT_MINT=EPjFWdd5AufqSSqeM2qN1xzybapC8G4wEGGkZwyTDt1v
EOF

echo "✅ Created .env file"
echo "📋 Environment variables:"
cat .env



