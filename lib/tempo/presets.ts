import type { Preset } from "./types"

export const BUILT_IN_PRESETS: Preset[] = [
  {
    id: "classic",
    name: "Classic",
    work: 25,
    shortBreak: 5,
    longBreak: 15,
    sessionsBeforeLongBreak: 4,
    builtIn: true,
  },
  {
    id: "deep-work",
    name: "Deep Work",
    work: 50,
    shortBreak: 10,
    longBreak: 20,
    sessionsBeforeLongBreak: 3,
    builtIn: true,
  },
  {
    id: "short-burst",
    name: "Short Burst",
    work: 15,
    shortBreak: 3,
    longBreak: 10,
    sessionsBeforeLongBreak: 4,
    builtIn: true,
  },
  {
    id: "ultradian",
    name: "Ultradian",
    work: 90,
    shortBreak: 20,
    longBreak: 30,
    sessionsBeforeLongBreak: 2,
    builtIn: true,
  },
  {
    id: "52-17",
    name: "52 / 17",
    work: 52,
    shortBreak: 17,
    longBreak: 25,
    sessionsBeforeLongBreak: 3,
    builtIn: true,
  },
]
