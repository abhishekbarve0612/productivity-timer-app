"use client"

import { useCallback, useEffect, useMemo, useRef, useState } from "react"
import type { PomodoroPhase, PomodoroSettings, TimerMode } from "@/lib/tempo/types"

export interface TimerComplete {
  mode: TimerMode
  phase: PomodoroPhase | null
  durationSec: number
}

interface UseTimerArgs {
  mode: TimerMode
  pomodoro: PomodoroSettings
  timerMinutes: number
  onComplete: (info: TimerComplete) => void
}

function phaseDurationSec(phase: PomodoroPhase, p: PomodoroSettings): number {
  switch (phase) {
    case "work":
      return p.work * 60
    case "shortBreak":
      return p.shortBreak * 60
    case "longBreak":
      return p.longBreak * 60
  }
}

export function useTimer({
  mode,
  pomodoro,
  timerMinutes,
  onComplete,
}: UseTimerArgs) {
  const [isRunning, setIsRunning] = useState(false)
  const [phase, setPhase] = useState<PomodoroPhase>("work")
  const [cycleCount, setCycleCount] = useState(0) // completed work sessions toward a long break
  const [remaining, setRemaining] = useState(pomodoro.work * 60)
  const [elapsed, setElapsed] = useState(0)

  const deadlineRef = useRef(0)
  const baseRef = useRef(0)
  const intervalRef = useRef<ReturnType<typeof setInterval> | null>(null)

  // Refs to read latest values inside the interval tick.
  const phaseRef = useRef(phase)
  const cycleRef = useRef(cycleCount)
  const modeRef = useRef(mode)
  const pomodoroRef = useRef(pomodoro)
  const onCompleteRef = useRef(onComplete)
  phaseRef.current = phase
  cycleRef.current = cycleCount
  modeRef.current = mode
  pomodoroRef.current = pomodoro
  onCompleteRef.current = onComplete

  const targetSec = useMemo(() => {
    if (mode === "stopwatch") return 0
    if (mode === "timer") return Math.max(1, Math.round(timerMinutes * 60))
    return phaseDurationSec(phase, pomodoro)
  }, [mode, timerMinutes, phase, pomodoro])

  const stopInterval = useCallback(() => {
    if (intervalRef.current) {
      clearInterval(intervalRef.current)
      intervalRef.current = null
    }
  }, [])

  // Keep idle countdowns synced to the current target (e.g. when settings change).
  useEffect(() => {
    if (!isRunning && mode !== "stopwatch") {
      setRemaining(targetSec)
    }
  }, [targetSec, isRunning, mode])

  // Reset transient state whenever the mode changes.
  useEffect(() => {
    stopInterval()
    setIsRunning(false)
    setElapsed(0)
    if (mode === "pomodoro") {
      setPhase("work")
      setCycleCount(0)
      setRemaining(pomodoroRef.current.work * 60)
    } else if (mode === "timer") {
      setRemaining(Math.max(1, Math.round(timerMinutes * 60)))
    }
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [mode])

  const advancePomodoro = useCallback(() => {
    const p = pomodoroRef.current
    const current = phaseRef.current
    let nextPhase: PomodoroPhase
    let nextCycle = cycleRef.current
    let autoStart = false

    if (current === "work") {
      nextCycle = cycleRef.current + 1
      if (nextCycle >= p.sessionsBeforeLongBreak) {
        nextPhase = "longBreak"
      } else {
        nextPhase = "shortBreak"
      }
      autoStart = p.autoStartBreaks
    } else {
      // leaving a break -> back to work
      nextPhase = "work"
      if (current === "longBreak") nextCycle = 0
      autoStart = p.autoStartWork
    }

    setPhase(nextPhase)
    setCycleCount(nextCycle)
    const nextTarget = phaseDurationSec(nextPhase, p)
    setRemaining(nextTarget)

    if (autoStart) {
      deadlineRef.current = Date.now() + nextTarget * 1000
      setIsRunning(true)
    } else {
      stopInterval()
      setIsRunning(false)
    }
  }, [stopInterval])

  const handleCountdownComplete = useCallback(() => {
    const m = modeRef.current
    onCompleteRef.current({
      mode: m,
      phase: m === "pomodoro" ? phaseRef.current : null,
      durationSec:
        m === "pomodoro"
          ? phaseDurationSec(phaseRef.current, pomodoroRef.current)
          : 0, // overwritten below for timer
    })
    if (m === "timer") {
      stopInterval()
      setIsRunning(false)
    } else {
      advancePomodoro()
    }
  }, [advancePomodoro, stopInterval])

  // Capture target seconds at completion time for the "timer" mode record.
  const targetSecRef = useRef(targetSec)
  targetSecRef.current = targetSec

  const tick = useCallback(() => {
    if (modeRef.current === "stopwatch") {
      setElapsed(Math.floor((Date.now() - baseRef.current) / 1000))
      return
    }
    const msLeft = deadlineRef.current - Date.now()
    if (msLeft <= 0) {
      setRemaining(0)
      stopInterval()
      // Provide the correct duration for timer-mode records.
      const m = modeRef.current
      if (m === "timer") {
        onCompleteRef.current({
          mode: "timer",
          phase: null,
          durationSec: targetSecRef.current,
        })
        setIsRunning(false)
      } else {
        handleCountdownComplete()
      }
      return
    }
    setRemaining(Math.ceil(msLeft / 1000))
  }, [handleCountdownComplete, stopInterval])

  // Run the interval while active.
  useEffect(() => {
    if (!isRunning) return
    intervalRef.current = setInterval(tick, 200)
    tick()
    return () => {
      if (intervalRef.current) clearInterval(intervalRef.current)
      intervalRef.current = null
    }
  }, [isRunning, tick])

  const start = useCallback(() => {
    if (isRunning) return
    if (modeRef.current === "stopwatch") {
      baseRef.current = Date.now() - elapsed * 1000
    } else {
      const secs = remaining > 0 ? remaining : targetSecRef.current
      setRemaining(secs)
      deadlineRef.current = Date.now() + secs * 1000
    }
    setIsRunning(true)
  }, [isRunning, elapsed, remaining])

  const pause = useCallback(() => {
    if (!isRunning) return
    stopInterval()
    if (modeRef.current === "stopwatch") {
      setElapsed(Math.floor((Date.now() - baseRef.current) / 1000))
    } else {
      setRemaining(Math.max(0, Math.ceil((deadlineRef.current - Date.now()) / 1000)))
    }
    setIsRunning(false)
  }, [isRunning, stopInterval])

  const toggle = useCallback(() => {
    if (isRunning) pause()
    else start()
  }, [isRunning, pause, start])

  /**
   * Reset the current segment. For the stopwatch, returns the elapsed seconds
   * that were cleared so the caller can log a completed session.
   */
  const reset = useCallback((): number => {
    stopInterval()
    setIsRunning(false)
    if (modeRef.current === "stopwatch") {
      const clearedFrom = isRunning
        ? Math.floor((Date.now() - baseRef.current) / 1000)
        : elapsed
      setElapsed(0)
      baseRef.current = Date.now()
      return clearedFrom
    }
    setRemaining(targetSecRef.current)
    return 0
  }, [stopInterval, isRunning, elapsed])

  const skip = useCallback(() => {
    if (modeRef.current !== "pomodoro") return
    advancePomodoro()
  }, [advancePomodoro])

  const displaySec = mode === "stopwatch" ? elapsed : remaining
  const progress =
    mode === "stopwatch"
      ? (elapsed % 60) / 60
      : targetSec > 0
        ? Math.min(1, (targetSec - remaining) / targetSec)
        : 0

  return {
    isRunning,
    phase,
    cycleCount,
    displaySec,
    targetSec,
    progress,
    start,
    pause,
    toggle,
    reset,
    skip,
  }
}
