"use client"

import { cn } from "@/lib/utils"

interface TimerRingProps {
  /** 0..1 fill */
  progress: number
  className?: string
  children: React.ReactNode
  /** show the moving fill or a static subtle ring (stopwatch idle) */
  dimmed?: boolean
  /** relative size multiplier applied to the px cap (1 = default) */
  scale?: number
  /** base px diameter at scale 1 */
  baseMax?: number
  /** viewport guards that prevent the ring from forcing a scrollbar */
  vwGuard?: number
  vhGuard?: number
}

export function TimerRing({
  progress,
  className,
  children,
  dimmed = false,
  scale = 1,
  baseMax = 320,
  vwGuard = 82,
  vhGuard = 52,
}: TimerRingProps) {
  const size = 320
  const stroke = 10
  const radius = (size - stroke) / 2
  const circumference = 2 * Math.PI * radius
  const offset = circumference * (1 - Math.min(1, Math.max(0, progress)))

  // The viewport guards always win on small screens so scaling never
  // introduces a scrollbar; the scaled px cap lets it grow on roomy screens.
  const maxWidth = `min(${vwGuard}vw, ${vhGuard}vh, ${Math.round(baseMax * scale)}px)`

  return (
    <div
      style={{ maxWidth }}
      className={cn(
        "@container relative flex aspect-square w-full items-center justify-center",
        className,
      )}
    >
      <svg
        viewBox={`0 0 ${size} ${size}`}
        className="h-full w-full -rotate-90"
        aria-hidden="true"
      >
        <circle
          cx={size / 2}
          cy={size / 2}
          r={radius}
          fill="none"
          stroke="currentColor"
          strokeWidth={stroke}
          className="text-border"
        />
        <circle
          cx={size / 2}
          cy={size / 2}
          r={radius}
          fill="none"
          stroke="currentColor"
          strokeWidth={stroke}
          strokeLinecap="round"
          strokeDasharray={circumference}
          strokeDashoffset={offset}
          className={cn(
            "text-primary transition-[stroke-dashoffset] duration-300 ease-linear",
            dimmed && "text-primary/40",
          )}
        />
      </svg>
      <div className="absolute inset-0 flex flex-col items-center justify-center">
        {children}
      </div>
    </div>
  )
}
