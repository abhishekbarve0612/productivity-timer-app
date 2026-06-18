# SwiftUI Primer (for React/TypeScript developers)

A fast tour of every SwiftUI/Swift concept this project uses, framed against
what you already know from React. Read this once and the rest of the code will
read like familiar territory.

## Views are structs, not functions

A SwiftUI view is a `struct` conforming to `View` with a `body`:

```swift
struct Greeting: View {
    var name: String                 // like a prop
    var body: some View {            // like the return of a function component
        Text("Hello, \(name)")
    }
}
```

`some View` means "some specific concrete view type I won't spell out" — the
compiler figures it out. Views are **value types**, cheap to recreate; SwiftUI
re-runs `body` when something it depends on changes, just like React re-renders.

## State: the property wrappers

| React | SwiftUI | Use |
|---|---|---|
| `useState` (local) | `@State` | view-private state |
| props | plain `let`/`var` on the struct | passed in by parent |
| `useContext` | `@Environment` | shared app-wide objects |
| state object | `@Observable` class + `@Bindable` | reference-type models |
| `value` + `onChange` | `@Binding` / `$value` | two-way binding |

### `@Observable` (the modern model object)

The `@Observable` macro (iOS 17+) turns a class into something SwiftUI tracks
automatically. Every stored property becomes a dependency — read it in a `body`
and that view re-renders when it changes. No `@Published`, no boilerplate:

```swift
@Observable final class AppStore {
    var mode: TimerMode = .pomodoro   // mutate this → views using it update
}
```

This is `TimerEngine` and `AppStore`. It replaces the older
`ObservableObject` + `@Published` pattern you'll see in tutorials.

### `@Environment` (dependency injection / context)

Inject once at the root, read anywhere:

```swift
RootView().environment(store)                       // provide
@Environment(AppStore.self) private var store        // consume
```

Same idea as `RemoteStateProvider` in the web app.

### `@Bindable` and `$` (two-way binding)

To get a writable binding into an `@Observable` object's property, wrap it with
`@Bindable`, then use `$`:

```swift
@Bindable var store = store
Picker("Mode", selection: $store.mode) { … }   // edits flow back into the store
TextField("Label", text: $store.label)
```

`$store.mode` is a `Binding<TimerMode>` — like passing both `value` and
`onChange` in one object.

## Layout: stacks instead of flexbox

```swift
VStack(spacing: 20) {   // column  (flex-direction: column)
    HStack { … }        // row     (flex-direction: row)
    ZStack { … }        // layered (position: absolute stacking)
    Spacer()            // flex-grow: 1
}
```

Modifiers chain like Tailwind classes, but **order matters** (each wraps the
previous):

```swift
Text("Hi")
    .font(.title)
    .padding()
    .background(.blue)      // padding first, then background → blue includes padding
```

## Lists and loops

`ForEach` is your `.map()`. Items need a stable identity (`Identifiable` or a
`id:` key path):

```swift
ForEach(store.checklist) { item in        // ChecklistItem is Identifiable
    Text(item.text)
}
ForEach(days, id: \.date) { day in … }     // explicit key
```

`List` gives you a native scrolling table with swipe-to-delete via `.onDelete`.

## Async: `async/await` and `Task`

Swift has `async/await` like JS. To call async code from a synchronous context
(e.g. a button), wrap it in a `Task` (like an un-awaited promise):

```swift
Button("Allow") {
    Task { await NotificationManager.shared.requestAuthorization() }
}
```

## Concurrency safety: `@MainActor`

UI must be touched on the main thread. `@MainActor` on a type or function
guarantees its code runs there — the compiler enforces it. `TimerEngine`,
`AppStore`, and the services are all `@MainActor`. This is why the timer's
`Timer` callback hops back with `Task { @MainActor in … }`.

## Optionals: the `?` and `if let`

Swift has no `null`/`undefined` — it has `Optional<T>`, written `T?`. You must
unwrap before use:

```swift
if let deadline = snapshot.deadline {   // runs only when non-nil
    schedule(at: deadline)
}
let body = label.isEmpty ? "Tempo" : label
```

## Enums are powerful

Swift enums can have methods and computed properties — we use them for
`TimerMode` and `PomodoroPhase`:

```swift
enum PomodoroPhase: String, Codable {
    case work, shortBreak, longBreak
    var label: String { … }      // behaviour lives on the enum
}
```

## Codable = JSON.parse / JSON.stringify

Conform a type to `Codable` and Swift generates encode/decode for free — that's
how `Persisted` serialises everything to the App Group:

```swift
struct AppSettings: Codable { … }
let data = try JSONEncoder().encode(settings)
let settings = try JSONDecoder().decode(AppSettings.self, from: data)
```

## Platform conditionals

`#if` is compile-time branching — we use it to share one codebase across iOS and
macOS:

```swift
#if os(iOS)
UIApplication.shared.isIdleTimerDisabled = true
#elseif canImport(IOKit)
// macOS power assertion
#endif
```

## Self-updating time views

Two SwiftUI tools mean we rarely run our own timer for *display*:

- `TimelineView(.periodic(from:by:))` — re-renders its body on a schedule (the
  wall clock, the menu-bar label).
- `Text(timerInterval:)` / `ProgressView(timerInterval:)` — count down to a
  `Date` entirely on their own (widgets, Live Activity).

That's the whole toolkit. Everything in `Shared/Views/` is built from these
pieces — open [`RootView.swift`](../Shared/Views/RootView.swift) with this page
beside you and it'll click.
