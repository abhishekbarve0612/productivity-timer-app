import type { MetadataRoute } from "next"

// Web App Manifest. Next.js serves this at /manifest.webmanifest and injects the
// <link rel="manifest"> automatically. Makes Tempo installable on a phone home
// screen as a standalone PWA.
export default function manifest(): MetadataRoute.Manifest {
  return {
    name: "Tempo — Focus Timer",
    short_name: "Tempo",
    description:
      "A calm, distraction-free productivity timer with Pomodoro, countdown, and stopwatch modes.",
    start_url: "/",
    display: "standalone",
    orientation: "portrait",
    background_color: "#0B0C0B",
    theme_color: "#0B0C0B",
    categories: ["productivity", "utilities"],
    icons: [
      { src: "/icon-192.png", sizes: "192x192", type: "image/png", purpose: "any" },
      { src: "/icon-512.png", sizes: "512x512", type: "image/png", purpose: "any" },
      {
        src: "/icon-maskable-512.png",
        sizes: "512x512",
        type: "image/png",
        purpose: "maskable",
      },
    ],
  }
}
