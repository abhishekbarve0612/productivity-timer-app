import { drizzle } from "drizzle-orm/node-postgres"
import { Pool } from "pg"
import * as schema from "./schema"

// A single shared pool for the whole app. There is no auth in this project —
// the database stores one global, shared state used by every instance.
const globalForDb = globalThis as unknown as { pool?: Pool }

// The Vercel Neon integration injects POSTGRES_URL; fall back to DATABASE_URL
// for local/manual setups.
const connectionString = process.env.POSTGRES_URL ?? process.env.DATABASE_URL

export const pool =
  globalForDb.pool ?? new Pool({ connectionString })

if (process.env.NODE_ENV !== "production") globalForDb.pool = pool

export const db = drizzle(pool, { schema })
