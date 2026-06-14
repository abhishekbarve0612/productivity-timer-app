"use client"

import { cn } from "@/lib/utils"

export function CycleDots({
  total,
  completed,
  className,
}: {
  total: number
  completed: number
  className?: string
}) {
  return (
    <div
      className={cn("flex items-center justify-center gap-2", className)}
      aria-label={`${completed} of ${total} sessions until a long break`}
    >
      {Array.from({ length: total }).map((_, i) => (
        <span
          key={i}
          className={cn(
            "size-2 rounded-full transition-colors",
            i < completed ? "bg-primary" : "bg-border",
          )}
        />
      ))}
    </div>
  )
}
