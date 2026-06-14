"use client"

import { useState } from "react"
import { Pencil, Plus, Trash2 } from "lucide-react"
import {
  Dialog,
  DialogContent,
  DialogDescription,
  DialogHeader,
  DialogTitle,
} from "@/components/ui/dialog"
import { Tabs, TabsContent, TabsList, TabsTrigger } from "@/components/ui/tabs"
import { Slider } from "@/components/ui/slider"
import { Switch } from "@/components/ui/switch"
import { Label } from "@/components/ui/label"
import { Input } from "@/components/ui/input"
import { Button } from "@/components/ui/button"
import { Separator } from "@/components/ui/separator"
import { ScrollArea } from "@/components/ui/scroll-area"
import { cn } from "@/lib/utils"
import {
  TIMER_SCALE_MAX,
  TIMER_SCALE_MIN,
  type AppSettings,
  type PomodoroSettings,
  type Preset,
} from "@/lib/tempo/types"

function DurationRow({
  label,
  value,
  min,
  max,
  unit = "min",
  onChange,
}: {
  label: string
  value: number
  min: number
  max: number
  unit?: string
  onChange: (v: number) => void
}) {
  return (
    <div className="flex flex-col gap-2">
      <div className="flex items-center justify-between">
        <Label className="text-sm">{label}</Label>
        <span className="font-mono text-sm tabular-nums text-muted-foreground">
          {value} {unit}
        </span>
      </div>
      <Slider
        value={value}
        min={min}
        max={max}
        step={1}
        onValueChange={(v) => onChange(Array.isArray(v) ? v[0] : v)}
      />
    </div>
  )
}

function ToggleRow({
  label,
  description,
  checked,
  onChange,
}: {
  label: string
  description?: string
  checked: boolean
  onChange: (v: boolean) => void
}) {
  return (
    <div className="flex items-center justify-between gap-4">
      <div className="flex flex-col">
        <span className="text-sm font-medium">{label}</span>
        {description && (
          <span className="text-xs text-muted-foreground">{description}</span>
        )}
      </div>
      <Switch checked={checked} onCheckedChange={onChange} />
    </div>
  )
}

export function SettingsDialog({
  open,
  onOpenChange,
  pomodoro,
  onPomodoroChange,
  settings,
  onSettingsChange,
  customPresets,
  onSavePreset,
  onUpdatePreset,
  onDeletePreset,
}: {
  open: boolean
  onOpenChange: (open: boolean) => void
  pomodoro: PomodoroSettings
  onPomodoroChange: (next: PomodoroSettings) => void
  settings: AppSettings
  onSettingsChange: (next: AppSettings) => void
  customPresets: Preset[]
  onSavePreset: (name: string) => void
  onUpdatePreset: (id: string, name: string) => void
  onDeletePreset: (id: string) => void
}) {
  const [presetName, setPresetName] = useState("")
  const [editingId, setEditingId] = useState<string | null>(null)
  const [editingName, setEditingName] = useState("")

  const setP = (patch: Partial<PomodoroSettings>) =>
    onPomodoroChange({ ...pomodoro, ...patch })
  const setS = (patch: Partial<AppSettings>) =>
    onSettingsChange({ ...settings, ...patch })

  return (
    <Dialog open={open} onOpenChange={onOpenChange}>
      <DialogContent className="sm:max-w-md">
        <DialogHeader>
          <DialogTitle>Settings</DialogTitle>
          <DialogDescription>
            Tune your sessions, presets, and preferences.
          </DialogDescription>
        </DialogHeader>

        <Tabs defaultValue="timer">
          <TabsList className="w-full">
            <TabsTrigger value="timer">Timer</TabsTrigger>
            <TabsTrigger value="presets">Presets</TabsTrigger>
            <TabsTrigger value="general">General</TabsTrigger>
          </TabsList>

          {/* Timer / Pomodoro settings */}
          <TabsContent value="timer">
            <ScrollArea className="max-h-[60vh]">
              <div className="flex flex-col gap-5 px-1 py-2">
                <DurationRow
                  label="Focus"
                  value={pomodoro.work}
                  min={1}
                  max={120}
                  onChange={(v) => setP({ work: v })}
                />
                <DurationRow
                  label="Short break"
                  value={pomodoro.shortBreak}
                  min={1}
                  max={60}
                  onChange={(v) => setP({ shortBreak: v })}
                />
                <DurationRow
                  label="Long break"
                  value={pomodoro.longBreak}
                  min={1}
                  max={60}
                  onChange={(v) => setP({ longBreak: v })}
                />
                <DurationRow
                  label="Sessions before long break"
                  value={pomodoro.sessionsBeforeLongBreak}
                  min={2}
                  max={8}
                  unit=""
                  onChange={(v) => setP({ sessionsBeforeLongBreak: v })}
                />
                <Separator />
                <ToggleRow
                  label="Auto-start breaks"
                  description="Begin breaks automatically when focus ends."
                  checked={pomodoro.autoStartBreaks}
                  onChange={(v) => setP({ autoStartBreaks: v })}
                />
                <ToggleRow
                  label="Auto-start focus"
                  description="Begin the next focus session automatically."
                  checked={pomodoro.autoStartWork}
                  onChange={(v) => setP({ autoStartWork: v })}
                />
              </div>
            </ScrollArea>
          </TabsContent>

          {/* Preset management */}
          <TabsContent value="presets">
            <div className="flex flex-col gap-4 px-1 py-2">
              <div className="flex items-center gap-2">
                <Input
                  value={presetName}
                  onChange={(e) => setPresetName(e.target.value)}
                  placeholder="Name a preset from current settings"
                  aria-label="New preset name"
                />
                <Button
                  size="icon"
                  aria-label="Save preset"
                  disabled={!presetName.trim()}
                  onClick={() => {
                    onSavePreset(presetName.trim())
                    setPresetName("")
                  }}
                >
                  <Plus />
                </Button>
              </div>
              <p className="text-xs text-muted-foreground">
                Saves the current {pomodoro.work}/{pomodoro.shortBreak}/
                {pomodoro.longBreak} configuration.
              </p>
              <Separator />
              {customPresets.length === 0 ? (
                <p className="py-6 text-center text-sm text-muted-foreground">
                  No custom presets yet.
                </p>
              ) : (
                <ul className="flex flex-col gap-1">
                  {customPresets.map((p) => (
                    <li
                      key={p.id}
                      className="flex items-center gap-2 rounded-lg px-2 py-1.5 hover:bg-muted/60"
                    >
                      {editingId === p.id ? (
                        <Input
                          autoFocus
                          value={editingName}
                          onChange={(e) => setEditingName(e.target.value)}
                          onKeyDown={(e) => {
                            if (e.key === "Enter" && editingName.trim()) {
                              onUpdatePreset(p.id, editingName.trim())
                              setEditingId(null)
                            }
                            if (e.key === "Escape") setEditingId(null)
                          }}
                          onBlur={() => {
                            if (editingName.trim())
                              onUpdatePreset(p.id, editingName.trim())
                            setEditingId(null)
                          }}
                          className="h-7"
                        />
                      ) : (
                        <>
                          <span className="flex-1 text-sm">{p.name}</span>
                          <span className="font-mono text-xs text-muted-foreground">
                            {p.work}/{p.shortBreak}/{p.longBreak}
                          </span>
                          <Button
                            variant="ghost"
                            size="icon-sm"
                            aria-label="Rename preset"
                            onClick={() => {
                              setEditingId(p.id)
                              setEditingName(p.name)
                            }}
                          >
                            <Pencil />
                          </Button>
                          <Button
                            variant="ghost"
                            size="icon-sm"
                            aria-label="Delete preset"
                            className="text-muted-foreground hover:text-destructive"
                            onClick={() => onDeletePreset(p.id)}
                          >
                            <Trash2 />
                          </Button>
                        </>
                      )}
                    </li>
                  ))}
                </ul>
              )}
            </div>
          </TabsContent>

          {/* General preferences */}
          <TabsContent value="general">
            <div className={cn("flex flex-col gap-5 px-1 py-2")}>
              <div className="flex flex-col gap-2">
                <div className="flex items-center justify-between">
                  <Label className="text-sm">Timer size</Label>
                  <span className="font-mono text-sm tabular-nums text-muted-foreground">
                    {Math.round(settings.timerScale * 100)}%
                  </span>
                </div>
                <Slider
                  value={settings.timerScale}
                  min={TIMER_SCALE_MIN}
                  max={TIMER_SCALE_MAX}
                  step={0.05}
                  onValueChange={(v) =>
                    setS({ timerScale: Array.isArray(v) ? v[0] : v })
                  }
                />
                <p className="text-xs text-muted-foreground">
                  Scales the timer ring up to a cap that won&apos;t cause
                  scrolling on smaller screens.
                </p>
              </div>
              <Separator />
              <ToggleRow
                label="Completion sound"
                description="Play a soft chime when a session ends."
                checked={settings.soundEnabled}
                onChange={(v) => setS({ soundEnabled: v })}
              />
              <ToggleRow
                label="Browser notifications"
                description="Notify me when a session ends."
                checked={settings.notificationsEnabled}
                onChange={(v) => setS({ notificationsEnabled: v })}
              />
              <ToggleRow
                label="Show clock seconds"
                description="Display seconds on the wall clock."
                checked={settings.showClockSeconds}
                onChange={(v) => setS({ showClockSeconds: v })}
              />
            </div>
          </TabsContent>
        </Tabs>
      </DialogContent>
    </Dialog>
  )
}
