"use client"

import { useEffect } from "react"

// Registers the service worker once on the client. Only in production, so it
// never interferes with hot-reload during development.
export function PwaRegister() {
  useEffect(() => {
    if (process.env.NODE_ENV !== "production") return
    if (!("serviceWorker" in navigator)) return
    const register = () =>
      navigator.serviceWorker
        .register("/sw.js")
        .catch((err) => console.log("[tempo] SW registration failed:", err?.message))
    window.addEventListener("load", register)
    return () => window.removeEventListener("load", register)
  }, [])

  return null
}
