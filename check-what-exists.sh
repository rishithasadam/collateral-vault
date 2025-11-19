#!/bin/bash
# Check what actually exists on Linux system

echo "🔍 Checking what exists in your directory..."
echo ""

cd ~/solana-projects/collateral_vault

echo "Current directory: $(pwd)"
echo ""
echo "Contents:"
ls -la

echo ""
echo "Checking for key directories:"
echo ""

if [ -d "backend" ]; then
    echo "✅ backend/ exists"
    ls -la backend/
else
    echo "❌ backend/ NOT FOUND"
fi

echo ""
if [ -d "frontend" ]; then
    echo "✅ frontend/ exists"
else
    echo "❌ frontend/ NOT FOUND"
fi

echo ""
if [ -d "programs" ]; then
    echo "✅ programs/ exists"
    ls -la programs/
else
    echo "❌ programs/ NOT FOUND"
fi

echo ""
if [ -d "database" ]; then
    echo "✅ database/ exists"
else
    echo "❌ database/ NOT FOUND"
fi

echo ""
echo "If directories are missing, you may need to:"
echo "1. Sync files from Windows to Linux"
echo "2. Or I can help you recreate the backend structure"




