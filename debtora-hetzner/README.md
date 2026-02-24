# DEBTORA CZ — Self-hosted Stack

Czech debt trading marketplace running on Hetzner VPS + Coolify.

## Stack

- **Frontend**: Static HTML/CSS/JS served by Nginx
- **Backend**: Node.js + Express REST API
- **Database**: PostgreSQL 16
- **Storage**: MinIO (S3-compatible)
- **Deployment**: Docker Compose via Coolify

## Quick Start

```bash
cp .env.example .env
# Edit .env with your values

docker-compose up -d
```

Web: http://localhost
Admin: http://localhost/admin (default password: debtora2024)
MinIO Console: http://localhost:9001

## Deploy

See [DEPLOY-GUIDE.md](DEPLOY-GUIDE.md) for full Hetzner + Coolify deployment instructions.

## Structure

```
├── backend/          Node.js Express API
│   ├── server.js     All API routes
│   ├── Dockerfile
│   └── package.json
├── frontend/         Static HTML/CSS/JS
│   ├── js/api.js     API client (no external SDK)
│   ├── admin.html    Admin panel
│   └── ... (add your HTML pages here)
├── sql/
│   └── init.sql      PostgreSQL schema + seed data
├── docker/
│   └── nginx.conf    Nginx reverse proxy config
├── docker-compose.yml
├── .env.example
└── DEPLOY-GUIDE.md
```
