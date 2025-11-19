#!/bin/bash
# Check project structure and create missing directories

echo "🔍 Checking project structure..."

cd ~/solana-projects/collateral_vault

# Check what exists
echo "Current structure:"
ls -la

echo ""
echo "Checking for backend directory..."
if [ ! -d "backend" ]; then
    echo "❌ Backend directory not found!"
    echo "Creating backend structure..."
    
    mkdir -p backend/src
    echo "✅ Created backend/src"
else
    echo "✅ Backend directory exists"
    ls -la backend/
fi

echo ""
echo "Checking for frontend directory..."
if [ ! -d "frontend" ]; then
    echo "❌ Frontend directory not found!"
    echo "Frontend needs to be created or synced"
else
    echo "✅ Frontend directory exists"
fi

echo ""
echo "Checking for database directory..."
if [ ! -d "database" ]; then
    echo "⚠️  Database directory not found"
    mkdir -p database
    echo "✅ Created database directory"
else
    echo "✅ Database directory exists"
fi

echo ""
echo "Checking Anchor program..."
if [ -d "programs/collateral_vault" ]; then
    echo "✅ Anchor program exists"
else
    echo "❌ Anchor program not found!"
fi

echo ""
echo "📋 Summary:"
echo "Run 'ls -la' to see what's actually in your directory"




