"use server"

import { db } from "@/lib/db"
import { appState } from "@/lib/db/schema"
import { sql } from "drizzle-orm"

/**
 * Read every stored slice of app state at once. Returns a plain object keyed by
 * the storage key, so the client can hydrate all of its state in one round trip.
 */
export async function getAllState(): Promise<Record<string, unknown>> {
  const rows = await db
    .select({ key: appState.key, value: appState.value })
    .from(appState)

  const out: Record<string, unknown> = {}
  for (const row of rows) out[row.key] = row.value
  return out
}

/**
 * Upsert a single slice of state. Because the app is single-user with no
 * realtime collaboration, a last-write-wins upsert is exactly what we want.
 */
export async function setState(key: string, value: unknown): Promise<void> {
  await db
    .insert(appState)
    .values({ key, value })
    .onConflictDoUpdate({
      target: appState.key,
      set: { value: sql`excluded.value`, updatedAt: sql`now()` },
    })
}
