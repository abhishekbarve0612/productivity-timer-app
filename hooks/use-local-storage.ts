"use client"

import { useCallback, useEffect, useState } from "react"

/**
 * Persisted state backed by localStorage. SSR-safe: starts with `initialValue`
 * and hydrates from storage after mount to avoid hydration mismatches.
 */
export function useLocalStorage<T>(key: string, initialValue: T) {
  const [value, setValue] = useState<T>(initialValue)
  const [hydrated, setHydrated] = useState(false)

  useEffect(() => {
    try {
      const raw = window.localStorage.getItem(key)
      if (raw !== null) {
        setValue(JSON.parse(raw) as T)
      }
    } catch {
      // ignore malformed/unavailable storage
    }
    setHydrated(true)
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [key])

  const update = useCallback(
    (next: T | ((prev: T) => T)) => {
      setValue((prev) => {
        const resolved =
          typeof next === "function" ? (next as (p: T) => T)(prev) : next
        try {
          window.localStorage.setItem(key, JSON.stringify(resolved))
        } catch {
          // ignore write failures (private mode, quota)
        }
        return resolved
      })
    },
    [key],
  )

  return [value, update, hydrated] as const
}
