#!/bin/bash
# Ancient Echoes - VPS Deploy Script
# Usage: bash deploy.sh <github-token>
set -e

if [ -z "$1" ]; then
  echo "Usage: bash deploy.sh <github-token>"
  exit 1
fi

echo "=== Ancient Echoes Deploy ==="

# Backup old code
echo "[1/6] Backing up old code..."
cd /var/www/the-isle-panel
mv backend backend-old 2>/dev/null || true
mv frontend frontend-old 2>/dev/null || true
rm -rf repo 2>/dev/null || true

# Clone private repo
echo "[2/6] Cloning from GitHub..."
git clone https://BeChamp7:$1@github.com/BeChamp7/the-isle-server.git repo

# Setup backend
echo "[3/6] Installing backend..."
cp backend-old/.env repo/backend/.env
cd repo/backend
npm install
npx tsc

# Setup frontend
echo "[4/6] Installing frontend..."
cd /var/www/the-isle-panel/repo/frontend-next
npm install
echo 'NEXT_PUBLIC_API_URL=http://193.37.213.74/api' > .env.local
npx next build

# Restart PM2
echo "[5/6] Restarting services..."
pm2 delete all
cd /var/www/the-isle-panel/repo/backend
pm2 start dist/server.js --name isle-backend
cd /var/www/the-isle-panel/repo/frontend-next
pm2 start npm --name isle-frontend -- start -- -p 3001
pm2 save

# Update nginx
echo "[6/6] Updating nginx..."
cat > /etc/nginx/sites-available/the-isle-panel << 'NGINX'
server {
    listen 80;
    server_name 193.37.213.74;

    location /api/ {
        proxy_pass http://127.0.0.1:3000/api/;
        proxy_http_version 1.1;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
    }

    location / {
        proxy_pass http://127.0.0.1:3001;
        proxy_http_version 1.1;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header Upgrade $http_upgrade;
        proxy_set_header Connection "upgrade";
    }
}
NGINX
nginx -t && systemctl reload nginx

echo ""
echo "=== DEPLOY COMPLETE ==="
echo "Panel: http://193.37.213.74"
pm2 status
