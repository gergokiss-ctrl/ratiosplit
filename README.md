# RatioSplit

Self-hosted shared expense tracker for two people (Next.js, Prisma, SQLite).

## Features

- Monthly expenses split by income ratio, 50/50, one person, custom percent, or excluded
- Trips, settled separately from the monthly expenses, with automatic exchange rates
- Travel spending statistics, CSV export, daily database backups
- Optional password via the `APP_PASSWORD` environment variable

## Local development

```bash
cp .env.example .env
npm install
npx prisma db push
npm run prisma:seed
npm run dev
```

Open http://localhost:3000. Run the tests with `npm test`.

## Deployment

Every push to `main` builds `ghcr.io/<owner>/ratiosplit:latest`. Use `deploy/docker-compose.ghcr.yml` on the server, then update with:

```bash
docker compose pull
docker compose up -d
```

The database is `/data/ratiosplit.db` inside the container. Back up the whole `data` folder.
