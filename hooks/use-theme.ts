"use client"

import { useCallback, useEffect, useState } from "react"

export type ThemePref = "light" | "dark" | "system"

const KEY = "tempo-theme"

function systemPrefersDark() {
  return (
    typeof window !== "undefined" &&
    window.matchMedia("(prefers-color-scheme: dark)").matches
  )
}

function apply(pref: ThemePref) {
  const isDark = pref === "dark" || (pref === "system" && systemPrefersDark())
  const c = document.documentElement.classList
  c.remove("light", "dark")
  c.add(isDark ? "dark" : "light")
}

export function useTheme() {
  const [pref, setPref] = useState<ThemePref>("system")
  const [resolved, setResolved] = useState<"light" | "dark">("light")

  useEffect(() => {
    const stored = (localStorage.getItem(KEY) as ThemePref | null) ?? "system"
    setPref(stored)
  }, [])

  useEffect(() => {
    apply(pref)
    setResolved(
      pref === "dark" || (pref === "system" && systemPrefersDark())
        ? "dark"
        : "light",
    )
    const mq = window.matchMedia("(prefers-color-scheme: dark)")
    const onChange = () => {
      if (pref === "system") {
        apply("system")
        setResolved(systemPrefersDark() ? "dark" : "light")
      }
    }
    mq.addEventListener("change", onChange)
    return () => mq.removeEventListener("change", onChange)
  }, [pref])

  const setTheme = useCallback((next: ThemePref) => {
    localStorage.setItem(KEY, next)
    setPref(next)
  }, [])

  const toggle = useCallback(() => {
    setResolved((current) => {
      const next = current === "dark" ? "light" : "dark"
      localStorage.setItem(KEY, next)
      setPref(next)
      return next
    })
  }, [])

  return { pref, resolved, setTheme, toggle }
}
