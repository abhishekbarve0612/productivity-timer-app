# productivity-timer-app

This is a [Next.js](https://nextjs.org) project bootstrapped with [v0](https://v0.app).

## Built with v0

This repository is linked to a [v0](https://v0.app) project. You can continue developing by visiting the link below -- start new chats to make changes, and v0 will push commits directly to this repo. Every merge to `main` will automatically deploy.

[Continue working on v0 →](https://v0.app/chat/projects/prj_kaOhX8qElGtjFbQHPxYlxnGYAyvE)

## Getting Started

1. Install dependencies:

   ```bash
   pnpm install
   ```

2. Provide a database connection. The app reads `POSTGRES_URL` (the variable the
   Vercel Neon integration injects), falling back to `DATABASE_URL`. For local
   dev, put it in `.env`:

   ```bash
   POSTGRES_URL=postgresql://<user>:<password>@<host>/<db>?sslmode=require
   ```

3. Create the (single) database table once:

   ```bash
   pnpm db:setup
   ```

4. Run the dev server:

   ```bash
   pnpm dev
   ```

Open [http://localhost:3000](http://localhost:3000).

## How state is stored

There are no users. All app state (timer mode, settings, presets, checklist,
history, etc.) is persisted as a single shared blob in Neon Postgres, so every
instance of the app sees the same state.

- `lib/db/*` — Drizzle ORM over `pg`, one `app_state(key, value jsonb, updated_at)` table.
- `app/actions/state.ts` — `getAllState` / `setState` server actions (last-write-wins upsert).
- `hooks/use-remote-storage.tsx` — loads state once, paints instantly from a
  localStorage cache, then reconciles from the database and debounces writes back.

## PWA / mobile

The app is an installable PWA (`app/manifest.ts` + `public/sw.js`). On a phone,
open the deployed URL and choose "Add to Home Screen" to install it as a
standalone app. Source SVGs for the icons live in `assets/icons/`.

## Learn More

To learn more, take a look at the following resources:

- [Next.js Documentation](https://nextjs.org/docs) - learn about Next.js features and API.
- [Learn Next.js](https://nextjs.org/learn) - an interactive Next.js tutorial.
- [v0 Documentation](https://v0.app/docs) - learn about v0 and how to use it.
