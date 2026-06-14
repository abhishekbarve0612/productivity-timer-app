/** Plays a soft two-note chime using the Web Audio API (no asset needed). */
export function playChime() {
  try {
    const AudioCtx =
      window.AudioContext ||
      (window as unknown as { webkitAudioContext: typeof AudioContext })
        .webkitAudioContext
    const ctx = new AudioCtx()
    const now = ctx.currentTime
    const notes = [523.25, 783.99] // C5, G5
    notes.forEach((freq, i) => {
      const osc = ctx.createOscillator()
      const gain = ctx.createGain()
      osc.type = "sine"
      osc.frequency.value = freq
      const start = now + i * 0.18
      gain.gain.setValueAtTime(0, start)
      gain.gain.linearRampToValueAtTime(0.18, start + 0.04)
      gain.gain.exponentialRampToValueAtTime(0.0001, start + 0.7)
      osc.connect(gain)
      gain.connect(ctx.destination)
      osc.start(start)
      osc.stop(start + 0.75)
    })
    setTimeout(() => ctx.close(), 1500)
  } catch {
    // audio not available
  }
}

export async function ensureNotificationPermission(): Promise<boolean> {
  if (typeof Notification === "undefined") return false
  if (Notification.permission === "granted") return true
  if (Notification.permission === "denied") return false
  const result = await Notification.requestPermission()
  return result === "granted"
}

export function sendNotification(title: string, body: string) {
  try {
    if (typeof Notification === "undefined") return
    if (Notification.permission === "granted") {
      new Notification(title, { body, silent: true })
    }
  } catch {
    // ignore
  }
}
