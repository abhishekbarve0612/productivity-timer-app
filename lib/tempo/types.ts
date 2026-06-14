export type TimerMode = "pomodoro" | "timer" | "stopwatch"

export type PomodoroPhase = "work" | "shortBreak" | "longBreak"

export interface PomodoroSettings {
  /** durations in minutes */
  work: number
  shortBreak: number
  longBreak: number
  /** number of work sessions before a long break */
  sessionsBeforeLongBreak: number
  autoStartBreaks: boolean
  autoStartWork: boolean
}

export interface Preset {
  id: string
  name: string
  work: number
  shortBreak: number
  longBreak: number
  sessionsBeforeLongBreak: number
  builtIn?: boolean
}

export interface ChecklistItem {
  id: string
  text: string
  done: boolean
}

export interface SessionRecord {
  id: string
  mode: TimerMode
  phase: PomodoroPhase | null
  label: string
  /** elapsed/target duration in seconds */
  durationSec: number
  itemsCompleted: number
  completedAt: number
}

export interface AppSettings {
  soundEnabled: boolean
  notificationsEnabled: boolean
  showClockSeconds: boolean
  /** default minutes for the countdown timer mode */
  timerMinutes: number
  /** relative size of the timer ring, 1 = default (range 0.8–1.6) */
  timerScale: number
}

export const TIMER_SCALE_MIN = 0.8
export const TIMER_SCALE_MAX = 1.6

export const DEFAULT_POMODORO: PomodoroSettings = {
  work: 25,
  shortBreak: 5,
  longBreak: 15,
  sessionsBeforeLongBreak: 4,
  autoStartBreaks: false,
  autoStartWork: false,
}

export const DEFAULT_SETTINGS: AppSettings = {
  soundEnabled: true,
  notificationsEnabled: false,
  showClockSeconds: false,
  timerMinutes: 10,
  timerScale: 1,
}
