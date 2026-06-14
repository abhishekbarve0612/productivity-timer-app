"use client"

import { useEffect, useState } from "react"
import { cn } from "@/lib/utils"

export function WallClock({
  showSeconds = false,
  className,
}: {
  showSeconds?: boolean
  className?: string
}) {
  const [now, setNow] = useState<Date | null>(null)

  useEffect(() => {
    setNow(new Date())
    const id = setInterval(() => setNow(new Date()), 1000)
    return () => clearInterval(id)
  }, [])

  const text = now
    ? now.toLocaleTimeString([], {
        hour: "2-digit",
        minute: "2-digit",
        ...(showSeconds ? { second: "2-digit" } : {}),
      })
    : "--:--"

  return (
    <span
      className={cn(
        "font-mono text-sm tabular-nums text-muted-foreground/70",
        className,
      )}
      aria-label="Current time"
    >
      {text}
    </span>
  )
}
