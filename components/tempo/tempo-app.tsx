"use client"

import { useCallback, useEffect, useMemo, useState } from "react"
import { History, ListChecks, Maximize2, Settings } from "lucide-react"
import { Button } from "@/components/ui/button"
import {
  RemoteStateProvider,
  useRemoteStorage,
} from "@/hooks/use-remote-storage"
import { useTimer, type TimerComplete } from "@/hooks/use-timer"
import {
  DEFAULT_POMODORO,
  DEFAULT_SETTINGS,
  type AppSettings,
  type ChecklistItem,
  type PomodoroSettings,
  type Preset,
  type SessionRecord,
  type TimerMode,
} from "@/lib/tempo/types"
import { BUILT_IN_PRESETS } from "@/lib/tempo/presets"
import { formatTime, modeLabel, phaseLabel } from "@/lib/tempo/format"
import {
  ensureNotificationPermission,
  playChime,
  sendNotification,
} from "@/lib/tempo/notify"
import { WallClock } from "./wall-clock"
import { ThemeToggle } from "./theme-toggle"
import { ModeSwitcher } from "./mode-switcher"
import { SessionLabel } from "./session-label"
import { TimerRing } from "./timer-ring"
import { TimerControls } from "./timer-controls"
import { CycleDots } from "./cycle-dots"
import { PresetBar } from "./preset-bar"
import { ChecklistPanel } from "./checklist-panel"
import { SettingsDialog } from "./settings-dialog"
import { HistoryDialog } from "./history-dialog"
import { FocusOverlay } from "./focus-overlay"
import { cn } from "@/lib/utils"

const uid = () =>
  typeof crypto !== "undefined" && crypto.randomUUID
    ? crypto.randomUUID()
    : Math.random().toString(36).slice(2)

const TIMER_QUICK_MINUTES = [5, 10, 15, 25, 45, 60]

export function TempoApp() {
  return (
    <RemoteStateProvider>
      <TempoAppInner />
    </RemoteStateProvider>
  )
}

function TempoAppInner() {
  const [mode, setMode] = useRemoteStorage<TimerMode>("tempo-mode", "pomodoro")
  const [pomodoro, setPomodoro] = useRemoteStorage<PomodoroSettings>(
    "tempo-pomodoro",
    DEFAULT_POMODORO,
  )
  const [settings, setSettings] = useRemoteStorage<AppSettings>(
    "tempo-settings",
    DEFAULT_SETTINGS,
  )
  const [label, setLabel] = useRemoteStorage<string>("tempo-label", "")
  const [checklist, setChecklist] = useRemoteStorage<ChecklistItem[]>(
    "tempo-checklist",
    [],
  )
  const [customPresets, setCustomPresets] = useRemoteStorage<Preset[]>(
    "tempo-presets",
    [],
  )
  const [history, setHistory] = useRemoteStorage<SessionRecord[]>(
    "tempo-history",
    [],
  )

  const [focusMode, setFocusMode] = useState(false)
  const [checklistOpen, setChecklistOpen] = useState(false)
  const [settingsOpen, setSettingsOpen] = useState(false)
  const [historyOpen, setHistoryOpen] = useState(false)

  const doneCount = useMemo(
    () => checklist.filter((i) => i.done).length,
    [checklist],
  )

  const onComplete = useCallback(
    (info: TimerComplete) => {
      const record: SessionRecord = {
        id: uid(),
        mode: info.mode,
        phase: info.phase,
        label: label.trim(),
        durationSec: info.durationSec,
        itemsCompleted: info.phase === "work" || info.mode !== "pomodoro" ? doneCount : 0,
        completedAt: Date.now(),
      }
      setHistory((prev) => [...prev, record])

      if (settings.soundEnabled) playChime()
      if (settings.notificationsEnabled) {
        const title =
          info.mode === "pomodoro" && info.phase
            ? `${phaseLabel(info.phase)} complete`
            : `${modeLabel(info.mode)} complete`
        sendNotification("Tempo", `${title}${label ? ` — ${label}` : ""}`)
      }
    },
    [label, doneCount, settings.soundEnabled, settings.notificationsEnabled, setHistory],
  )

  const timer = useTimer({
    mode,
    pomodoro,
    timerMinutes: settings.timerMinutes,
    onComplete,
  })

  // Log a stopwatch session when it is reset with meaningful elapsed time.
  const handleReset = useCallback(() => {
    const cleared = timer.reset()
    if (mode === "stopwatch" && cleared >= 1) {
      setHistory((prev) => [
        ...prev,
        {
          id: uid(),
          mode: "stopwatch",
          phase: null,
          label: label.trim(),
          durationSec: cleared,
          itemsCompleted: doneCount,
          completedAt: Date.now(),
        },
      ])
    }
  }, [timer, mode, label, doneCount, setHistory])

  // Request permission when notifications get enabled.
  useEffect(() => {
    if (settings.notificationsEnabled) {
      ensureNotificationPermission().then((granted) => {
        if (!granted) setSettings((s) => ({ ...s, notificationsEnabled: false }))
      })
    }
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [settings.notificationsEnabled])

  const timeText = formatTime(timer.displaySec)
  const phaseText =
    mode === "pomodoro" ? phaseLabel(timer.phase) : modeLabel(mode)

  // Keep the browser tab title in sync.
  useEffect(() => {
    if (timer.isRunning) {
      document.title = `${timeText} · ${phaseText}`
    } else {
      document.title = "Tempo — Focus Timer"
    }
    return () => {
      document.title = "Tempo — Focus Timer"
    }
  }, [timeText, phaseText, timer.isRunning])

  // Keyboard shortcuts.
  useEffect(() => {
    const onKey = (e: KeyboardEvent) => {
      const target = e.target as HTMLElement | null
      const typing =
        target &&
        (target.tagName === "INPUT" ||
          target.tagName === "TEXTAREA" ||
          target.isContentEditable)
      if (typing) return

      if (e.key === " " || e.code === "Space") {
        e.preventDefault()
        timer.toggle()
      } else if (e.key === "r" || e.key === "R") {
        handleReset()
      } else if (e.key === "f" || e.key === "F") {
        setFocusMode((v) => !v)
      } else if (e.key === "Escape") {
        setFocusMode(false)
      }
    }
    window.addEventListener("keydown", onKey)
    return () => window.removeEventListener("keydown", onKey)
  }, [timer, handleReset])

  // Preset handling.
  const allPresets = useMemo(
    () => [...BUILT_IN_PRESETS, ...customPresets],
    [customPresets],
  )
  const activePresetId = useMemo(() => {
    const match = allPresets.find(
      (p) =>
        p.work === pomodoro.work &&
        p.shortBreak === pomodoro.shortBreak &&
        p.longBreak === pomodoro.longBreak &&
        p.sessionsBeforeLongBreak === pomodoro.sessionsBeforeLongBreak,
    )
    return match?.id ?? null
  }, [allPresets, pomodoro])

  const applyPreset = useCallback(
    (p: Preset) => {
      setPomodoro((prev) => ({
        ...prev,
        work: p.work,
        shortBreak: p.shortBreak,
        longBreak: p.longBreak,
        sessionsBeforeLongBreak: p.sessionsBeforeLongBreak,
      }))
    },
    [setPomodoro],
  )

  const savePreset = useCallback(
    (name: string) => {
      setCustomPresets((prev) => [
        ...prev,
        {
          id: uid(),
          name,
          work: pomodoro.work,
          shortBreak: pomodoro.shortBreak,
          longBreak: pomodoro.longBreak,
          sessionsBeforeLongBreak: pomodoro.sessionsBeforeLongBreak,
        },
      ])
    },
    [pomodoro, setCustomPresets],
  )

  // Checklist handlers.
  const addItem = useCallback(
    (text: string) =>
      setChecklist((prev) => [...prev, { id: uid(), text, done: false }]),
    [setChecklist],
  )
  const toggleItem = useCallback(
    (id: string) =>
      setChecklist((prev) =>
        prev.map((i) => (i.id === id ? { ...i, done: !i.done } : i)),
      ),
    [setChecklist],
  )
  const deleteItem = useCallback(
    (id: string) => setChecklist((prev) => prev.filter((i) => i.id !== id)),
    [setChecklist],
  )

  const showSkip = mode === "pomodoro"
  const dimmedRing = mode === "stopwatch" && !timer.isRunning

  return (
    <main className="relative flex min-h-dvh flex-col">
      {/* Top bar */}
      <header className="flex items-center justify-between gap-4 px-5 py-4 sm:px-8">
        <div className="flex items-center gap-3">
          <WallClock showSeconds={settings.showClockSeconds} />
        </div>
        <div className="flex items-center gap-1">
          <Button
            variant="ghost"
            size="icon"
            onClick={() => setChecklistOpen(true)}
            aria-label="Session tasks"
            className="relative text-muted-foreground"
          >
            <ListChecks />
            {checklist.length > 0 && (
              <span className="absolute top-1 right-1 size-1.5 rounded-full bg-primary" />
            )}
          </Button>
          <Button
            variant="ghost"
            size="icon"
            onClick={() => setHistoryOpen(true)}
            aria-label="History"
            className="text-muted-foreground"
          >
            <History />
          </Button>
          <Button
            variant="ghost"
            size="icon"
            onClick={() => setSettingsOpen(true)}
            aria-label="Settings"
            className="text-muted-foreground"
          >
            <Settings />
          </Button>
          <ThemeToggle />
        </div>
      </header>

      {/* Hero */}
      <div className="flex flex-1 flex-col items-center justify-center gap-5 px-5 pb-8">
        <ModeSwitcher mode={mode} onChange={setMode} />

        <div className="w-full max-w-sm">
          <SessionLabel value={label} onChange={setLabel} />
        </div>

        <TimerRing
          progress={timer.progress}
          dimmed={dimmedRing}
          scale={settings.timerScale}
          vhGuard={42}
        >
          <span className="text-[clamp(0.625rem,3.4cqw,0.875rem)] font-medium tracking-widest text-muted-foreground uppercase">
            {phaseText}
          </span>
          <span className="mt-1 font-mono text-[clamp(2.75rem,19cqw,5.5rem)] font-light tabular-nums tracking-tight">
            {timeText}
          </span>
          {mode === "pomodoro" && (
            <CycleDots
              total={pomodoro.sessionsBeforeLongBreak}
              completed={timer.cycleCount}
              className="mt-4"
            />
          )}
        </TimerRing>

        <TimerControls
          isRunning={timer.isRunning}
          onToggle={timer.toggle}
          onReset={handleReset}
          onSkip={timer.skip}
          showSkip={showSkip}
        />

        {/* Mode-specific quick options */}
        {mode === "pomodoro" && (
          <PresetBar
            presets={allPresets}
            activeId={activePresetId}
            onApply={applyPreset}
          />
        )}
        {mode === "timer" && (
          <div className="flex flex-wrap items-center justify-center gap-2">
            {TIMER_QUICK_MINUTES.map((m) => (
              <button
                key={m}
                onClick={() => setSettings((s) => ({ ...s, timerMinutes: m }))}
                className={cn(
                  "rounded-full border px-3 py-1 text-xs font-medium transition-colors outline-none focus-visible:ring-2 focus-visible:ring-ring",
                  settings.timerMinutes === m && !timer.isRunning
                    ? "border-primary bg-primary/10 text-primary"
                    : "border-border text-muted-foreground hover:border-foreground/30 hover:text-foreground",
                )}
              >
                {m} min
              </button>
            ))}
          </div>
        )}

        <Button
          variant="ghost"
          size="sm"
          onClick={() => setFocusMode(true)}
          className="text-muted-foreground"
        >
          <Maximize2 data-icon="inline-start" />
          Focus
        </Button>
      </div>

      {/* Overlays & panels */}
      <FocusOverlay
        active={focusMode}
        timeText={timeText}
        phaseText={phaseText}
        label={label}
        progress={timer.progress}
        dimmedRing={dimmedRing}
        scale={settings.timerScale}
        isRunning={timer.isRunning}
        onToggle={timer.toggle}
        onReset={handleReset}
        onSkip={timer.skip}
        showSkip={showSkip}
        onExit={() => setFocusMode(false)}
      />

      <ChecklistPanel
        open={checklistOpen}
        onOpenChange={setChecklistOpen}
        items={checklist}
        onAdd={addItem}
        onToggle={toggleItem}
        onDelete={deleteItem}
        onClear={() => setChecklist([])}
      />

      <SettingsDialog
        open={settingsOpen}
        onOpenChange={setSettingsOpen}
        pomodoro={pomodoro}
        onPomodoroChange={setPomodoro}
        settings={settings}
        onSettingsChange={setSettings}
        customPresets={customPresets}
        onSavePreset={savePreset}
        onUpdatePreset={(id, name) =>
          setCustomPresets((prev) =>
            prev.map((p) => (p.id === id ? { ...p, name } : p)),
          )
        }
        onDeletePreset={(id) =>
          setCustomPresets((prev) => prev.filter((p) => p.id !== id))
        }
      />

      <HistoryDialog
        open={historyOpen}
        onOpenChange={setHistoryOpen}
        records={history}
        onClear={() => setHistory([])}
      />
    </main>
  )
}
