"use client"

import {
  createContext,
  useCallback,
  useContext,
  useEffect,
  useRef,
  useState,
} from "react"
import { getAllState, setState } from "@/app/actions/state"

type Store = Record<string, unknown>

interface RemoteStateContextValue {
  store: Store
  loaded: boolean
  set: (key: string, next: unknown | ((prev: unknown) => unknown)) => void
}

const RemoteStateContext = createContext<RemoteStateContextValue | null>(null)

const CACHE_PREFIX = "tempo-cache:"
const DEBOUNCE_MS = 500

function readCache(): Store {
  if (typeof window === "undefined") return {}
  const out: Store = {}
  try {
    for (let i = 0; i < window.localStorage.length; i++) {
      const k = window.localStorage.key(i)
      if (!k || !k.startsWith(CACHE_PREFIX)) continue
      const raw = window.localStorage.getItem(k)
      if (raw === null) continue
      out[k.slice(CACHE_PREFIX.length)] = JSON.parse(raw)
    }
  } catch {
    // ignore malformed / unavailable storage
  }
  return out
}

function writeCache(key: string, value: unknown) {
  try {
    window.localStorage.setItem(CACHE_PREFIX + key, JSON.stringify(value))
  } catch {
    // ignore write failures (private mode, quota)
  }
}

/**
 * Loads all shared state from the database once, exposes it through context,
 * and persists writes back to the database (debounced). localStorage is used
 * only as an instant-paint cache; the database is the source of truth that is
 * shared across every instance of the app.
 */
export function RemoteStateProvider({
  children,
}: {
  children: React.ReactNode
}) {
  const [store, setStore] = useState<Store>({})
  const [loaded, setLoaded] = useState(false)
  const timers = useRef<Map<string, ReturnType<typeof setTimeout>>>(new Map())

  // Hydrate: instant from cache, then reconcile from the database (server wins).
  useEffect(() => {
    const cached = readCache()
    if (Object.keys(cached).length) setStore(cached)

    let cancelled = false
    getAllState()
      .then((remote) => {
        if (cancelled) return
        setStore((prev) => ({ ...prev, ...remote }))
        for (const [k, v] of Object.entries(remote)) writeCache(k, v)
      })
      .catch((err) => {
        console.log("[v0] getAllState failed, using cache only:", err?.message)
      })
      .finally(() => {
        if (!cancelled) setLoaded(true)
      })

    return () => {
      cancelled = true
    }
  }, [])

  const scheduleSave = useCallback((key: string, value: unknown) => {
    const existing = timers.current.get(key)
    if (existing) clearTimeout(existing)
    const t = setTimeout(() => {
      timers.current.delete(key)
      setState(key, value).catch((err) =>
        console.log("[v0] setState failed for", key, err?.message),
      )
    }, DEBOUNCE_MS)
    timers.current.set(key, t)
  }, [])

  const set = useCallback(
    (key: string, next: unknown | ((prev: unknown) => unknown)) => {
      setStore((prev) => {
        const resolved =
          typeof next === "function"
            ? (next as (p: unknown) => unknown)(prev[key])
            : next
        writeCache(key, resolved)
        scheduleSave(key, resolved)
        return { ...prev, [key]: resolved }
      })
    },
    [scheduleSave],
  )

  return (
    <RemoteStateContext.Provider value={{ store, loaded, set }}>
      {children}
    </RemoteStateContext.Provider>
  )
}

/**
 * Drop-in replacement for `useLocalStorage`, backed by the shared database.
 * Returns `[value, update, loaded]` with the same semantics.
 */
export function useRemoteStorage<T>(key: string, initialValue: T) {
  const ctx = useContext(RemoteStateContext)
  if (!ctx) {
    throw new Error("useRemoteStorage must be used within a RemoteStateProvider")
  }
  const { store, set, loaded } = ctx

  const value = (key in store ? (store[key] as T) : initialValue) as T

  const update = useCallback(
    (next: T | ((prev: T) => T)) => {
      set(
        key,
        typeof next === "function"
          ? (prev: unknown) =>
              (next as (p: T) => T)(
                (prev === undefined ? initialValue : prev) as T,
              )
          : next,
      )
    },
    // initialValue is intentionally captured once; keys are static per call site
    // eslint-disable-next-line react-hooks/exhaustive-deps
    [key, set],
  )

  return [value, update, loaded] as const
}
