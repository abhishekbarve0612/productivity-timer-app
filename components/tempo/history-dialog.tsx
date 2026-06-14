"use client"

import { useMemo } from "react"
import { Trash2 } from "lucide-react"
import {
  Dialog,
  DialogContent,
  DialogDescription,
  DialogHeader,
  DialogTitle,
} from "@/components/ui/dialog"
import { Button } from "@/components/ui/button"
import { Separator } from "@/components/ui/separator"
import { ScrollArea } from "@/components/ui/scroll-area"
import {
  formatDuration,
  isFocusRecord,
  lastSevenDays,
  modeLabel,
  phaseLabel,
  startOfDay,
  startOfWeek,
} from "@/lib/tempo/format"
import type { SessionRecord } from "@/lib/tempo/types"

function Stat({ label, value }: { label: string; value: string }) {
  return (
    <div className="flex flex-col gap-1 rounded-xl border border-border bg-card p-3">
      <span className="text-xs text-muted-foreground">{label}</span>
      <span className="font-mono text-lg font-medium tabular-nums">{value}</span>
    </div>
  )
}

export function HistoryDialog({
  open,
  onOpenChange,
  records,
  onClear,
}: {
  open: boolean
  onOpenChange: (open: boolean) => void
  records: SessionRecord[]
  onClear: () => void
}) {
  const stats = useMemo(() => {
    const todayStart = startOfDay(Date.now())
    const weekStart = startOfWeek(Date.now())
    let todaySec = 0
    let weekSec = 0
    let pomodoros = 0
    for (const r of records) {
      if (r.mode === "pomodoro" && r.phase === "work") pomodoros += 1
      if (!isFocusRecord(r)) continue
      if (r.completedAt >= todayStart) todaySec += r.durationSec
      if (r.completedAt >= weekStart) weekSec += r.durationSec
    }
    return { todaySec, weekSec, pomodoros }
  }, [records])

  const week = useMemo(() => lastSevenDays(records), [records])
  const maxSec = Math.max(60, ...week.map((d) => d.seconds))

  const recent = useMemo(
    () => [...records].sort((a, b) => b.completedAt - a.completedAt).slice(0, 15),
    [records],
  )

  return (
    <Dialog open={open} onOpenChange={onOpenChange}>
      <DialogContent className="sm:max-w-lg">
        <DialogHeader>
          <DialogTitle>History</DialogTitle>
          <DialogDescription>Your focus over time.</DialogDescription>
        </DialogHeader>

        <ScrollArea className="max-h-[65vh]">
          <div className="flex flex-col gap-5 px-1 py-1">
            <div className="grid grid-cols-3 gap-2">
              <Stat label="Today" value={formatDuration(stats.todaySec)} />
              <Stat label="This week" value={formatDuration(stats.weekSec)} />
              <Stat label="Pomodoros" value={String(stats.pomodoros)} />
            </div>

            {/* 7-day bar chart */}
            <div className="rounded-xl border border-border bg-card p-4">
              <div className="mb-3 text-xs text-muted-foreground">
                Focus time, last 7 days
              </div>
              <div className="flex h-32 items-end justify-between gap-2">
                {week.map((d) => (
                  <div
                    key={d.date}
                    className="flex flex-1 flex-col items-center gap-2"
                  >
                    <div className="flex w-full flex-1 items-end">
                      <div
                        className="w-full rounded-t-md bg-primary transition-all"
                        style={{
                          height: `${Math.max(
                            d.seconds > 0 ? 6 : 0,
                            (d.seconds / maxSec) * 100,
                          )}%`,
                        }}
                        title={formatDuration(d.seconds)}
                      />
                    </div>
                    <span className="text-[10px] text-muted-foreground">
                      {d.label}
                    </span>
                  </div>
                ))}
              </div>
            </div>

            {/* Recent sessions */}
            <div className="flex flex-col gap-1">
              <div className="px-1 text-xs text-muted-foreground">
                Recent sessions
              </div>
              {recent.length === 0 ? (
                <p className="py-6 text-center text-sm text-muted-foreground">
                  No sessions logged yet.
                </p>
              ) : (
                <ul className="flex flex-col">
                  {recent.map((r) => (
                    <li
                      key={r.id}
                      className="flex items-center gap-3 border-b border-border/60 py-2 last:border-0"
                    >
                      <span className="size-2 shrink-0 rounded-full bg-primary/70" />
                      <div className="flex min-w-0 flex-1 flex-col">
                        <span className="truncate text-sm">
                          {r.label ||
                            (r.mode === "pomodoro" && r.phase
                              ? phaseLabel(r.phase)
                              : modeLabel(r.mode))}
                        </span>
                        <span className="text-xs text-muted-foreground">
                          {modeLabel(r.mode)}
                          {r.mode === "pomodoro" && r.phase
                            ? ` · ${phaseLabel(r.phase)}`
                            : ""}
                          {r.itemsCompleted > 0
                            ? ` · ${r.itemsCompleted} done`
                            : ""}
                        </span>
                      </div>
                      <div className="flex shrink-0 flex-col items-end">
                        <span className="font-mono text-sm tabular-nums">
                          {formatDuration(r.durationSec)}
                        </span>
                        <span className="text-xs text-muted-foreground">
                          {new Date(r.completedAt).toLocaleString([], {
                            month: "short",
                            day: "numeric",
                            hour: "2-digit",
                            minute: "2-digit",
                          })}
                        </span>
                      </div>
                    </li>
                  ))}
                </ul>
              )}
            </div>

            {records.length > 0 && (
              <>
                <Separator />
                <Button
                  variant="ghost"
                  size="sm"
                  onClick={onClear}
                  className="self-start text-muted-foreground hover:text-destructive"
                >
                  <Trash2 data-icon="inline-start" />
                  Clear history
                </Button>
              </>
            )}
          </div>
        </ScrollArea>
      </DialogContent>
    </Dialog>
  )
}
