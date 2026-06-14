"use client"

import { Pause, Play, RotateCcw, SkipForward } from "lucide-react"
import { Button } from "@/components/ui/button"
import { cn } from "@/lib/utils"

export function TimerControls({
  isRunning,
  onToggle,
  onReset,
  onSkip,
  showSkip,
  className,
}: {
  isRunning: boolean
  onToggle: () => void
  onReset: () => void
  onSkip?: () => void
  showSkip?: boolean
  className?: string
}) {
  return (
    <div className={cn("flex items-center justify-center gap-3", className)}>
      <Button
        variant="ghost"
        size="icon-lg"
        onClick={onReset}
        aria-label="Reset"
        className="rounded-full text-muted-foreground"
      >
        <RotateCcw />
      </Button>

      <Button
        size="lg"
        onClick={onToggle}
        className="h-14 min-w-36 rounded-full text-base"
      >
        {isRunning ? <Pause data-icon="inline-start" /> : <Play data-icon="inline-start" />}
        {isRunning ? "Pause" : "Start"}
      </Button>

      {showSkip ? (
        <Button
          variant="ghost"
          size="icon-lg"
          onClick={onSkip}
          aria-label="Skip"
          className="rounded-full text-muted-foreground"
        >
          <SkipForward />
        </Button>
      ) : (
        // keep the layout balanced when skip is hidden
        <span className="size-9" aria-hidden="true" />
      )}
    </div>
  )
}
