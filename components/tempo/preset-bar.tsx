"use client"

import { cn } from "@/lib/utils"
import type { Preset } from "@/lib/tempo/types"

export function PresetBar({
  presets,
  activeId,
  onApply,
  className,
}: {
  presets: Preset[]
  activeId: string | null
  onApply: (preset: Preset) => void
  className?: string
}) {
  return (
    <div
      className={cn("flex flex-wrap items-center justify-center gap-2", className)}
    >
      {presets.map((p) => {
        const active = p.id === activeId
        return (
          <button
            key={p.id}
            onClick={() => onApply(p)}
            className={cn(
              "rounded-full border px-3 py-1 text-xs font-medium transition-colors outline-none focus-visible:ring-2 focus-visible:ring-ring",
              active
                ? "border-primary bg-primary/10 text-primary"
                : "border-border text-muted-foreground hover:border-foreground/30 hover:text-foreground",
            )}
            title={`${p.work} / ${p.shortBreak} / ${p.longBreak} min`}
          >
            {p.name}
          </button>
        )
      })}
    </div>
  )
}
