import { jsonb, pgTable, text, timestamp } from "drizzle-orm/pg-core"

/**
 * A single global key/value store. There are no users in this app — all data
 * is shared across every instance, and only one instance writes at a time, so
 * a simple keyed JSON blob per slice of app state is all we need.
 */
export const appState = pgTable("app_state", {
  key: text("key").primaryKey(),
  value: jsonb("value").notNull(),
  updatedAt: timestamp("updated_at", { withTimezone: true })
    .notNull()
    .defaultNow(),
})

export type AppStateRow = typeof appState.$inferSelect
