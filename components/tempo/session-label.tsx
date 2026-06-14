"use client"

import { Input } from "@/components/ui/input"
import { cn } from "@/lib/utils"

export function SessionLabel({
  value,
  onChange,
  className,
}: {
  value: string
  onChange: (value: string) => void
  className?: string
}) {
  return (
    <Input
      value={value}
      onChange={(e) => onChange(e.target.value)}
      placeholder="What are you focusing on?"
      aria-label="Session label"
      className={cn(
        "h-auto border-0 bg-transparent text-center text-base shadow-none placeholder:text-muted-foreground/60 focus-visible:ring-0 dark:bg-transparent",
        className,
      )}
    />
  )
}
