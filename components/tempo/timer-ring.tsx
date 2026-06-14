"use client"

import { cn } from "@/lib/utils"

interface TimerRingProps {
  /** 0..1 fill */
  progress: number
  className?: string
  children: React.ReactNode
  /** show the moving fill or a static subtle ring (stopwatch idle) */
  dimmed?: boolean
}

export function TimerRing({
  progress,
  className,
  children,
  dimmed = false,
}: TimerRingProps) {
  const size = 320
  const stroke = 10
  const radius = (size - stroke) / 2
  const circumference = 2 * Math.PI * radius
  const offset = circumference * (1 - Math.min(1, Math.max(0, progress)))

  return (
    <div
      className={cn(
        "relative flex aspect-square w-full max-w-[min(80vw,420px)] items-center justify-center",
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
