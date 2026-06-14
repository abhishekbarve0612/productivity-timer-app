import type { PomodoroPhase, TimerMode } from "./types"

/** Format seconds as M:SS, or H:MM:SS when an hour or more. */
export function formatTime(totalSeconds: number): string {
  const s = Math.max(0, Math.floor(totalSeconds))
  const hours = Math.floor(s / 3600)
  const minutes = Math.floor((s % 3600) / 60)
  const seconds = s % 60
  const pad = (n: number) => n.toString().padStart(2, "0")
  if (hours > 0) {
    return `${hours}:${pad(minutes)}:${pad(seconds)}`
  }
  return `${minutes}:${pad(seconds)}`
}

/** Compact label like "1h 25m" or "45m" used for stats. */
export function formatDuration(totalSeconds: number): string {
  const s = Math.max(0, Math.floor(totalSeconds))
  const hours = Math.floor(s / 3600)
  const minutes = Math.round((s % 3600) / 60)
  if (hours > 0) {
    return minutes > 0 ? `${hours}h ${minutes}m` : `${hours}h`
  }
  if (minutes > 0) return `${minutes}m`
  return `${s}s`
}

export function phaseLabel(phase: PomodoroPhase): string {
  switch (phase) {
    case "work":
      return "Focus"
    case "shortBreak":
      return "Short Break"
    case "longBreak":
      return "Long Break"
  }
}

export function modeLabel(mode: TimerMode): string {
  switch (mode) {
    case "pomodoro":
      return "Pomodoro"
    case "timer":
      return "Timer"
    case "stopwatch":
      return "Stopwatch"
  }
}

const DAY_MS = 24 * 60 * 60 * 1000

export function startOfDay(ts: number): number {
  const d = new Date(ts)
  d.setHours(0, 0, 0, 0)
  return d.getTime()
}

export function startOfWeek(ts: number): number {
  const d = new Date(startOfDay(ts))
  // Week starts on Monday.
  const day = (d.getDay() + 6) % 7
  return d.getTime() - day * DAY_MS
}

/** Returns the last 7 day buckets (oldest first) with total focus seconds. */
export function lastSevenDays(
  records: { completedAt: number; durationSec: number; mode: string; phase: string | null }[],
): { date: number; label: string; seconds: number }[] {
  const today = startOfDay(Date.now())
  const buckets: { date: number; label: string; seconds: number }[] = []
  for (let i = 6; i >= 0; i--) {
    const date = today - i * DAY_MS
    const label = new Date(date).toLocaleDateString(undefined, {
      weekday: "short",
    })
    buckets.push({ date, label, seconds: 0 })
  }
  for (const r of records) {
    if (!isFocusRecord(r)) continue
    const day = startOfDay(r.completedAt)
    const bucket = buckets.find((b) => b.date === day)
    if (bucket) bucket.seconds += r.durationSec
  }
  return buckets
}

/** A "focus" record counts toward focus-time stats (work sessions, timers, stopwatch). */
export function isFocusRecord(r: { mode: string; phase: string | null }): boolean {
  if (r.mode === "pomodoro") return r.phase === "work"
  return true
}
