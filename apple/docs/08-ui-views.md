# The Views

This is the guided tour of `apple/Shared/Views/`. Each file is a small, focused SwiftUI view, and each one teaches a concept you'll reach for constantly. Where it helps, I map each view back to the web component it replaces, so your React mental model has somewhere to hook.

A quick orientation before we start, because three patterns show up in almost every file:

- **`@Environment(AppStore.self)`** — pulls the shared store out of the environment. This is dependency injection: a parent put the store in with `.environment(store)` (see `docs/07-menu-bar-macos.md`), and any descendant can read it without prop-drilling. It's the SwiftUI analogue of React Context's `useContext`.
- **`@Bindable var store = store`** — the store is `@Observable`. Reading a property subscribes the view to that property's changes (no `useSelector`, no manual subscription). But to get a *two-way binding* — a `$store.mode` you can hand to a control that writes back — you re-wrap it with `@Bindable`. Then `$store.mode` is a `Binding`, roughly `[value, setValue]` fused into one object.
- **`some View` / `@ViewBuilder`** — `some View` is "an opaque concrete view type the compiler figures out." `@ViewBuilder` is the magic that lets you write `if`/`switch` and multiple sibling views inside a body, like JSX fragments.

Now the tour.

## RootView.swift — the screen

The web counterpart is `tempo-app.tsx`: the top-level layout that stitches the header, mode switcher, timer, controls, and modals together.

```swift
// apple/Shared/Views/RootView.swift
struct RootView: View {
    @Environment(AppStore.self) private var store

    @State private var showChecklist = false
    @State private var showSettings = false
    @State private var showHistory = false
    ...
    var body: some View {
        @Bindable var store = store
        VStack(spacing: 20) {
            header
            Spacer(minLength: 0)
            ModeSwitcher(mode: $store.mode)
            TextField("Add a session label…", text: $store.label)
            TimerRing(progress: engine.progress, color: color, ...) { ... }
            TimerControls(...)
            modeOptions
            ...
        }
    }
}
```

Concepts on display:

- **Local UI state with `@State`.** `showChecklist`, `showSettings`, `showHistory` are booleans owned by this view — exactly like a `useState` toggle for "is the modal open." Shared *app* state lives in the store; ephemeral *view* state lives in `@State`.
- **Layout containers.** `VStack` stacks children vertically; `Spacer(minLength: 0)` is flexible empty space that pushes content apart — think `flex: 1` gaps. The whole thing reads like a flexbox column.
- **Reading the store subscribes you.** `engine.progress`, `store.timeText`, `engine.cycleCount` — simply *referencing* these inside `body` makes the view redraw when they change. Every timer tick updates `store.timeText`, which re-renders the time, with zero subscription code. The doc comment in the file calls this out.
- **Presentation modifiers.** Modals are attached as *modifiers* on the content, driven by a boolean binding:

```swift
.fullScreenCoverCompat(isPresented: $store.focusMode) { FocusView() }
.sheet(isPresented: $showChecklist) { ChecklistView() }
.sheet(isPresented: $showSettings)  { SettingsView() }
.sheet(isPresented: $showHistory)   { HistoryView() }
```

`.sheet` is the native modal (a card that slides up on iOS, a panel on macOS) — your `<Dialog>` / `<Modal>`. `.fullScreenCover` is a modal with no peek-through; it's iOS-only, so the file defines a small `fullScreenCoverCompat` extension that falls back to `.sheet` on macOS:

```swift
extension View {
    @ViewBuilder
    func fullScreenCoverCompat<Content: View>(
        isPresented: Binding<Bool>, @ViewBuilder content: @escaping () -> Content
    ) -> some View {
        #if os(iOS)
        fullScreenCover(isPresented: isPresented, content: content)
        #else
        sheet(isPresented: isPresented, content: content)
        #endif
    }
}
```

This is a great first example of a **custom view modifier**: a reusable cross-platform behavior, the SwiftUI equivalent of a small wrapper component or HOC.

`modeOptions` is also worth a glance — it's a `@ViewBuilder` computed property that `switch`es on the mode to show preset chips, quick-minute chips, or nothing. Returning different view trees from a `switch` is what `@ViewBuilder` enables.

## TimerRing.swift — the progress ring (and generics)

Replaces `timer-ring.tsx` (the SVG circle with the time in the middle).

```swift
// apple/Shared/Views/TimerRing.swift
struct TimerRing<Content: View>: View {
    var progress: Double
    var color: Color
    var dimmed: Bool = false
    var scale: Double = 1
    @ViewBuilder var content: () -> Content

    var body: some View {
        ZStack {
            Circle().stroke(Color.primary.opacity(0.08), lineWidth: lineWidth)   // track
            Circle()
                .trim(from: 0, to: max(0.0001, progress))                        // progress arc
                .stroke(color.opacity(dimmed ? 0.35 : 1),
                        style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))                                    // start at 12 o'clock
                .animation(.easeOut(duration: 0.25), value: progress)
            VStack(spacing: 2) { content() }
        }
        ...
    }
}
```

Three ideas packed into one small file:

- **`ZStack` layers views** on the z-axis: track circle, progress arc, then the centre content on top. CSS would use absolute positioning; here it's a stack.
- **`Circle().trim(from:to:)`** draws a *partial* arc. Sweeping `to:` from 0→1 animates the ring filling up — this is the native version of animating an SVG `stroke-dashoffset`. `.rotationEffect(.degrees(-90))` rotates the start point to 12 o'clock; `.animation(..., value: progress)` says "animate whenever `progress` changes."
- **Generics + `@ViewBuilder` for children.** `TimerRing<Content: View>` is generic over whatever you put in the middle, and `@ViewBuilder var content: () -> Content` lets callers pass a *block of views* — exactly like React's `children`. That's why `RootView` and `FocusView` can both drop completely different content into the same ring:

```swift
TimerRing(progress: engine.progress, color: color, scale: ...) {
    Text(store.phaseText.uppercased())
    Text(store.timeText).font(.system(size: 56, ...))
    if store.mode == .pomodoro { CycleDots(...) }
}
```

The `scale` param echoes the web app's CSS scaling, letting the ring grow with the user's `timerScale` setting.

## ModeSwitcher.swift — the segmented Picker

Replaces the mode tab bar (Pomodoro / Timer / Stopwatch).

```swift
// apple/Shared/Views/ModeSwitcher.swift
struct ModeSwitcher: View {
    @Binding var mode: TimerMode

    var body: some View {
        Picker("Mode", selection: $mode) {
            ForEach(TimerMode.allCases) { m in
                Text(m.label).tag(m)
            }
        }
        .pickerStyle(.segmented)
    }
}
```

- **`@Binding`** means this view doesn't *own* `mode` — it borrows a two-way reference from its parent (`RootView` passes `$store.mode`). The web analogue is `value` + `onChange` collapsed into one prop. The child writes, the parent's source of truth updates.
- **`Picker` + `.pickerStyle(.segmented)`** is the iOS/macOS segmented control. `ForEach(TimerMode.allCases)` iterates the enum (`allCases` comes free from `CaseIterable`), and `.tag(m)` ties each segment to the value it selects. Note the *same* `Picker(.segmented)` appears in the menu-bar panel — one idiom, reused.

## TimerControls.swift — the buttons

Replaces the start/pause/reset/skip button row.

```swift
// apple/Shared/Views/TimerControls.swift
struct TimerControls: View {
    var isRunning: Bool
    var showSkip: Bool
    var color: Color
    var onToggle: () -> Void
    var onReset: () -> Void
    var onSkip: () -> Void
    ...
}
```

The lesson here is **callbacks as props**. This view holds *no* state and knows *nothing* about the engine. It takes plain closures (`onToggle`, `onReset`, `onSkip`) and some display flags. That's why both `RootView`, `FocusView`, and `MenuBarContent` can reuse it — each wires the closures to `engine.toggle`, `store.resetTimer`, `engine.skip`. It's a textbook "dumb/presentational component." Note the skip button uses `.opacity(showSkip ? 1 : 0)` plus `.disabled(!showSkip)` to reserve its layout slot even when hidden, so the row doesn't reflow between modes — and `.buttonStyle(.borderedProminent)` with `.tint(color)` gives the native filled-button look.

## SettingsView.swift — Form, Stepper, Toggle, Slider

Replaces `settings-dialog.tsx`.

```swift
// apple/Shared/Views/SettingsView.swift
NavigationStack {
    Form {
        Section("Pomodoro") {
            stepper("Focus", value: $store.pomodoro.work, range: 1...180, unit: "min")
            ...
            Toggle("Auto-start breaks", isOn: $store.pomodoro.autoStartBreaks)
        }
        Section("Display") {
            Toggle("Show clock seconds", isOn: $store.settings.showClockSeconds)
            Slider(value: $store.settings.timerScale,
                   in: AppSettings.scaleMin...AppSettings.scaleMax)
        }
        ...
    }
    .navigationTitle("Settings")
    .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
}
```

The concept here is **native form controls that bind straight to your model**:

- **`Form` + `Section`** render the standard grouped settings look — rounded grouped rows on iOS, a tidy pane on macOS. You don't style it; the platform does. This is the biggest "let the OS do the work" win in the whole app versus hand-built web form CSS.
- **`Toggle(isOn:)`** is a switch bound to a `Bool` — `$store.settings.soundEnabled`. **`Slider(value:in:)`** binds a `Double` over a range. **`Stepper(value:in:)`** is a − / + control over an `Int` range; the file wraps it in a tiny `stepper(...)` helper to standardize the "label … value unit" layout.
- Every control's `$...` binding writes *directly* into the store, so changing a setting mutates the single source of truth and (via the store's observers) immediately reflects everywhere — no `onChange` handlers to wire per field.
- **`@Environment(\.dismiss)`** gives the view a `dismiss()` action to close itself, called by the "Done" toolbar button. **`@available`-free, platform-free** — this all just works on both. Note the `#if os(iOS)` around the Haptics toggle: a setting that only makes sense on a phone.
- The "My Presets" section uses `ForEach` + `.onDelete` (see ChecklistView below) for swipe-to-delete.

## HistoryView.swift — List plus a hand-rolled bar chart

Replaces the stats/history panel.

```swift
// apple/Shared/Views/HistoryView.swift
List {
    Section("This week") {
        WeeklyBars(days: Stats.lastSevenDays(store.history)).frame(height: 120)
        LabeledContent("Focus today", value: Formatting.duration(...))
    }
    Section("Sessions") {
        ForEach(recent) { record in HStack { ... } }
    }
}
```

- **`List`** is the native scrolling list (think a virtualized `<ul>` with platform styling). `Section` adds headers. `ForEach(recent)` renders a row per `SessionRecord`.
- The clean part: **no charting library.** `WeeklyBars` draws seven bars by hand:

```swift
private struct WeeklyBars: View {
    var days: [(date: Date, label: String, seconds: Int)]
    var body: some View {
        HStack(alignment: .bottom, spacing: 8) {
            ForEach(days, id: \.date) { day in
                VStack(spacing: 4) {
                    RoundedRectangle(cornerRadius: 3)
                        .fill(day.seconds > 0 ? Color.orange : Color.primary.opacity(0.1))
                        .frame(height: barHeight(day.seconds))
                        .frame(maxHeight: .infinity, alignment: .bottom)
                    Text(day.label).font(.caption2)
                }
            }
        }
    }
}
```

Each bar is just a `RoundedRectangle` whose `height` is scaled against the week's max. An `HStack(alignment: .bottom)` baselines them, and the inner `.frame(maxHeight: .infinity, alignment: .bottom)` makes short bars sit on the floor. This shows that SwiftUI shapes + frames are enough for simple data viz — you reach for the `Charts` framework only when you need axes, interaction, etc. Note `ForEach(days, id: \.date)`: when items aren't `Identifiable`, you supply a key path as the identity, like React's `key`.

## ChecklistView.swift — List with onDelete

Replaces the session task list / checklist component.

```swift
// apple/Shared/Views/ChecklistView.swift
List {
    Section {
        HStack { TextField("New task…", text: $newItem).onSubmit(add); Button("Add", action: add) }
    }
    Section {
        ForEach(store.checklist) { item in
            Button { store.toggleItem(id: item.id) } label: {
                HStack {
                    Image(systemName: item.done ? "checkmark.circle.fill" : "circle")
                    Text(item.text).strikethrough(item.done)
                }
            }
            .buttonStyle(.plain)
        }
        .onDelete { idx in
            idx.map { store.checklist[$0].id }.forEach(store.deleteItem)
        }
    }
}
```

The headline feature is **`.onDelete`**: attach it to a `ForEach` inside a `List` and you get native swipe-to-delete for free, including the animation and the red "Delete" affordance. The closure hands you an `IndexSet` of rows to remove; here it maps indices to stable `id`s and calls `store.deleteItem`. Implementing this from scratch on the web (swipe gesture, animation, hit-testing) is real work; here it's one modifier. Also note `TextField(...).onSubmit(add)` — pressing Return adds the task, the native version of an `onKeyDown` Enter handler — and tapping a row toggles `done`, rendered with an SF Symbol that swaps between an empty and filled circle.

## FocusView.swift — the full-screen cover

Replaces the distraction-free / fullscreen mode.

```swift
// apple/Shared/Views/FocusView.swift
ZStack {
    Color.black.ignoresSafeArea()
    VStack(spacing: 28) {
        if !store.label.isEmpty { Text(store.label) }
        TimerRing(progress: engine.progress, color: color,
                  scale: max(store.settings.timerScale, 1.2)) {
            Text(store.phaseText.uppercased())
            Text(store.timeText).font(.system(size: 72, weight: .ultraLight, design: .rounded))
        }
        TimerControls(...)
    }
    // top-right close button …
}
.preferredColorScheme(.dark)
```

This view is presented by `RootView` via `.fullScreenCoverCompat($store.focusMode)`. Lessons:

- **`Color.black.ignoresSafeArea()`** paints edge to edge, under the notch and home indicator — the native "go full bleed" escape hatch.
- **Composition pays off.** Focus mode is *not* a new timer; it's the same `TimerRing` and `TimerControls`, just bigger (`scale: max(..., 1.2)`, a 72pt time) and on black. Because those components take their data as parameters and their actions as closures, reusing them here is trivial. This is the recurring theme of the whole Views folder: small, parameterized, store-agnostic pieces, recombined per surface (window, focus mode, menu bar).
- **`.preferredColorScheme(.dark)`** forces dark styling for this screen regardless of the system setting — a scoped theme override.

## Tinker

1. **Feel `@ViewBuilder` content.** In `RootView`'s `TimerRing { ... }` block, add a new line like `Text("stay focused").font(.footnote).foregroundStyle(.secondary)` under the time. It just appears, because the ring renders whatever children you pass. Now try wrapping two of the `Text`s in a plain `if store.mode == .pomodoro { ... }` — confirm conditional children work too.

2. **Break, then fix, a binding.** In `ModeSwitcher`, change `selection: $mode` to `selection: .constant(.timer)`. The segmented control will visually lock to "Timer" and ignore taps — a vivid demonstration that a `Binding` is a *two-way* connection, and a constant one is read-only. Restore `$mode`.

3. **Add a row to Settings.** In `SettingsView`'s "Alerts" section, add `Toggle("Tick every second", isOn: $store.settings.soundEnabled)` (reusing an existing flag, or add a new `Bool` to `AppSettings`). Notice you didn't write any change handler — the `Form` row binds straight to the model and the store persists it. Then add `.onDelete` to a `ForEach` somewhere it isn't yet and watch swipe-to-delete light up.

4. **Reuse a component on a new surface.** Drop a small `TimerRing(progress: engine.progress, color: color, scale: 0.6) { Text(store.timeText) }` into the History view's header section. It should render correctly with no new wiring — proving these views are genuinely standalone and composable, the central design idea of this folder.
