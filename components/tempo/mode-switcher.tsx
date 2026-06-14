"use client"

import { cn } from "@/lib/utils"
import type { TimerMode } from "@/lib/tempo/types"

const MODES: { value: TimerMode; label: string }[] = [
  { value: "pomodoro", label: "Pomodoro" },
  { value: "timer", label: "Timer" },
  { value: "stopwatch", label: "Stopwatch" },
]

export function ModeSwitcher({
  mode,
  onChange,
}: {
  mode: TimerMode
  onChange: (mode: TimerMode) => void
}) {
  return (
    <div
      role="tablist"
      aria-label="Timer mode"
      className="inline-flex items-center gap-1 rounded-full border border-border bg-card p-1"
    >
      {MODES.map((m) => {
        const active = m.value === mode
        return (
          <button
            key={m.value}
            role="tab"
            aria-selected={active}
            onClick={() => onChange(m.value)}
            className={cn(
              "rounded-full px-4 py-1.5 text-sm font-medium transition-colors outline-none focus-visible:ring-2 focus-visible:ring-ring",
              active
                ? "bg-primary text-primary-foreground"
                : "text-muted-foreground hover:text-foreground",
            )}
          >
            {m.label}
          </button>
        )
      })}
    </div>
  )
}
