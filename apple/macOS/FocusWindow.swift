#if os(macOS)
import SwiftUI
import AppKit

/// Hosts `FocusView` in a borderless, screensaver-level window that covers the
/// whole display — Dock and menu bar included — so entering focus truly blacks
/// out everything but the timer. Driven by `AppStore.focusMode` via
/// `FocusWindowBridge`.
@MainActor
final class FocusWindowController {
    private var window: NSWindow?

    func present(store: AppStore) {
        guard window == nil, let screen = NSScreen.main else { return }

        let panel = FocusPanel(
            contentRect: screen.frame,
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        panel.level = .screenSaver                 // above Dock + menu bar
        panel.isOpaque = true
        panel.backgroundColor = .black
        panel.hasShadow = false
        panel.isReleasedWhenClosed = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]

        let host = NSHostingView(
            rootView: FocusView(onExit: { store.focusMode = false }).environment(store)
        )
        host.frame = screen.frame
        host.autoresizingMask = [.width, .height]
        panel.contentView = host

        panel.alphaValue = 0
        panel.setFrame(screen.frame, display: true)
        panel.makeKeyAndOrderFront(nil)
        panel.makeFirstResponder(host)
        NSApp.activate(ignoringOtherApps: true)

        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.45
            panel.animator().alphaValue = 1
        }
        window = panel
    }

    func dismiss() {
        guard let panel = window else { return }
        window = nil
        NSCursor.unhide()                          // safety net if cursor was hidden
        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = 0.3
            panel.animator().alphaValue = 0
        }, completionHandler: {
            panel.orderOut(nil)
        })
    }
}

/// Borderless windows can't become key by default; the overlay needs key status
/// so its SwiftUI buttons and the ESC handler (`onExitCommand`) receive events.
private final class FocusPanel: NSWindow {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
}

/// A zero-size bridge dropped into the SwiftUI tree; opens or closes the overlay
/// window in step with `isPresented`, keeping `AppStore.focusMode` the single
/// source of truth.
struct FocusWindowBridge: NSViewRepresentable {
    var isPresented: Bool
    var store: AppStore

    func makeNSView(context: Context) -> NSView { NSView(frame: .zero) }

    func updateNSView(_ nsView: NSView, context: Context) {
        if isPresented {
            context.coordinator.controller.present(store: store)
        } else {
            context.coordinator.controller.dismiss()
        }
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    @MainActor final class Coordinator {
        let controller = FocusWindowController()
    }
}
#endif
