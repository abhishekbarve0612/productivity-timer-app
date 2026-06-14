// One-time database setup: creates the single shared app_state table.
// Run with:  node --env-file=.env scripts/db-setup.mjs
import { Pool } from "pg"

const connectionString = process.env.POSTGRES_URL ?? process.env.DATABASE_URL
if (!connectionString) {
  console.error("Missing POSTGRES_URL / DATABASE_URL in environment.")
  process.exit(1)
}

const pool = new Pool({ connectionString })

try {
  const { rows } = await pool.query("select version()")
  console.log("Connected:", rows[0].version.split(",")[0])

  await pool.query(`
    create table if not exists app_state (
      key text primary key,
      value jsonb not null,
      updated_at timestamptz not null default now()
    )
  `)
  console.log("Table app_state is ready.")

  const count = await pool.query("select count(*)::int as n from app_state")
  console.log("Rows currently stored:", count.rows[0].n)
} catch (err) {
  console.error("Database setup failed:", err.message)
  process.exitCode = 1
} finally {
  await pool.end()
}
