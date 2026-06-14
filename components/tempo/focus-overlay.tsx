"use client"

import { Minimize2 } from "lucide-react"
import { Button } from "@/components/ui/button"
import { TimerRing } from "./timer-ring"
import { TimerControls } from "./timer-controls"

export function FocusOverlay({
  active,
  timeText,
  phaseText,
  label,
  progress,
  dimmedRing,
  isRunning,
  onToggle,
  onReset,
  onSkip,
  showSkip,
  onExit,
  scale = 1,
}: {
  active: boolean
  timeText: string
  phaseText: string
  label: string
  progress: number
  dimmedRing: boolean
  isRunning: boolean
  onToggle: () => void
  onReset: () => void
  onSkip?: () => void
  showSkip?: boolean
  onExit: () => void
  scale?: number
}) {
  if (!active) return null

  return (
    <div className="fixed inset-0 z-50 flex flex-col items-center justify-center gap-10 bg-background/95 backdrop-blur-sm">
      <Button
        variant="ghost"
        size="icon"
        onClick={onExit}
        aria-label="Exit focus mode"
        className="absolute top-5 right-5 text-muted-foreground"
      >
        <Minimize2 />
      </Button>

      <div className="flex flex-col items-center gap-3">
        <span className="text-sm font-medium tracking-wide text-muted-foreground uppercase">
          {phaseText}
        </span>
        {label && (
          <span className="max-w-md text-balance text-center text-lg text-foreground/80">
            {label}
          </span>
        )}
      </div>

      <TimerRing
        progress={progress}
        dimmed={dimmedRing}
        scale={scale}
        baseMax={520}
        vhGuard={62}
      >
        <span className="font-mono text-[clamp(3rem,20cqw,7rem)] font-light tabular-nums tracking-tight">
          {timeText}
        </span>
      </TimerRing>

      <TimerControls
        isRunning={isRunning}
        onToggle={onToggle}
        onReset={onReset}
        onSkip={onSkip}
        showSkip={showSkip}
      />

      <span className="absolute bottom-6 text-xs text-muted-foreground/60">
        Press Esc to exit · Space to start or pause
      </span>
    </div>
  )
}
