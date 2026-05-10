# CLAUDE.md — GAdd

Engineering notes for Claude / agent sessions in this repo. Read this before editing.

## 1. What this is

macOS 14+ menu-bar app (`LSUIElement = true`, no Dock icon). SwiftUI + AppKit hybrid. Quick-adds calendar events from natural-language text. Pipeline: local `NSDataDetector`-based parser first; Anthropic Claude Haiku fallback (forced tool call) only when the local parser fails *and* the user opted in. Writes via EventKit.

Xcode-built executable target `GAdd`, project regenerated from `project.yml` via [XcodeGen](https://github.com/yonaskolb/XcodeGen). `Package.swift` exposes only the parser core (`GAddCore`) plus a `GAddTests` test target so `swift test` can run the parser unit tests without a full Xcode toolchain. The app itself is **not** built via SwiftPM — it depends on `KeyboardShortcuts`, AppKit, EventKit, and a hand-managed `Info.plist` that only Xcode wires together.

## 2. Build / run / regenerate

These commands are pre-allowlisted in `.claude/settings.local.json`, so they run without a permission prompt:

```bash
xcodegen generate
xcodebuild -project GAdd.xcodeproj -scheme GAdd -configuration Debug \
  -derivedDataPath build -destination 'platform=macOS' build
open build/Build/Products/Debug/GAdd.app
```

- Re-run `xcodegen generate` after **adding/removing source files** or changing `project.yml` / `Info.plist`.
- App bundle path: `build/Build/Products/Debug/GAdd.app`.
- Tests:
  - Xcode/CI: `xcodebuild -project GAdd.xcodeproj -scheme GAddTests -destination 'platform=macOS' test`.
  - SwiftPM: `swift test` (only runs the `GAddCore` parser tests; needs an Xcode-toolchain `XCTest`, not Command Line Tools alone).
  - Test sources live in `Tests/GAddTests/`. Use the `#if SWIFT_PACKAGE / #else` import guard already in the existing test files when adding new ones — Xcode imports `@testable import GAdd`, SwiftPM imports `@testable import GAddCore`.
- `swift build --target GAddCore` is the cheapest compile-check for the parser. It does not produce a runnable `.app`.

## 3. Architecture map

One line per file. Re-read the file before editing — another agent may have changed it.

| Path | Role |
|---|---|
| `GAdd/GAddApp.swift` | `@main` shell. `Settings` scene. Injects `CalendarService` env object. |
| `GAdd/AppDelegate.swift` | `NSStatusItem` setup, hotkey wiring, owns `PopupController` + `CalendarService`, requests EventKit access on launch. `openSettings()` flips activation policy to `.regular` before sending `showSettingsWindow:` (required for `LSUIElement` apps) and restores `.accessory` on close. |
| `GAdd/Util/Shortcuts.swift` | `KeyboardShortcuts.Name.showPopup` — default chord `⌃⌥⌘⇧G`. |
| `GAdd/Popup/PopupPanel.swift` | `NSPanel`, non-activating, floating, transient, `.canJoinAllSpaces`. |
| `GAdd/Popup/PopupController.swift` | Constructs panel + `NSHostingView<PopupView>`. `toggle()` shows/hides and centers. |
| `GAdd/Popup/PopupViewModel.swift` | Debounced parse pipeline, Keychain gate, save-to-EventKit, cancel-on-input-change. |
| `GAdd/Popup/PopupView.swift` | SwiftUI: text field, live preview, calendar `Menu` picker, status row, `local`/`AI` source badge. |
| `GAdd/Parsing/ParsedEvent.swift` | `ParsedEvent` model + `ParseSource` (`.local` / `.llm`) + `ParseResult`. |
| `GAdd/Parsing/LocalParser.swift` | `NSDataDetector` for date, regex for duration (requires explicit `for`/`lasting` lead so phrases like "in 10 minutes" aren't misread as a duration), bails on recurrence hints (`every`, `weekly`, `each tuesday`, …). |
| `GAdd/Parsing/LLMParser.swift` | POST to `https://api.anthropic.com/v1/messages`, model `claude-haiku-4-5`, forced `tool_choice` of `create_event`, ISO8601-flex date decode. |
| `GAdd/Calendar/CalendarService.swift` | `EKEventStore`. macOS 14 path: `requestFullAccessToEvents`. Lists writable calendars; saves events. |
| `GAdd/Calendar/RRuleMapper.swift` | RFC 5545 RRULE string → `EKRecurrenceRule`. Supports `FREQ`, `INTERVAL`, `BYDAY`, `UNTIL`, `COUNT`. |
| `GAdd/Util/AppPrefs.swift` | `UserDefaults` keys `preferredCalendarID`, `useLLMFallback` (defaults true). |
| `GAdd/Util/KeychainHelper.swift` | Generic-password item. service `com.uri.gadd.anthropic`, account `api-key`. |
| `GAdd/Settings/SettingsView.swift` | Form: hotkey recorder, calendar picker, LLM toggle, secure API key field. |

## 4. Parse pipeline

```
input change → debounce (handled per-keystroke in PopupViewModel.onInputChanged)
  └─ LocalParser.parse(raw)
       ├─ ok → preview (source = .local)
       └─ throws (noDateFound | recurrenceLikely | emptyTitle)
            ├─ AppPrefs.useLLMFallback && KeychainHelper.getAPIKey() not empty
            │     → 350 ms sleep → LLMParser.parse(raw)
            │          ├─ ok → preview (source = .llm)
            │          └─ throws → status = error message, preview = nil
            └─ else → status = "Need more detail (date/time)…"
```

The in-flight `previewTask` is cancelled on every keystroke. Submit (`⏎`) just calls `CalendarService.save(preview.event, to: cal)` — there is no separate confirm step and no undo.

## 5. macOS / entitlements gotchas

- Sandbox **OFF**, hardened runtime **ON** (see `project.yml`). Enabling sandbox would break global hotkey registration.
- `Info.plist` ships `NSCalendarsFullAccessUsageDescription` and `NSCalendarsUsageDescription`. First launch triggers the TCC prompt.
- `LSUIElement = true` — no Dock icon. Settings opens via the status-bar menu (`AppDelegate.openSettings`) or `⌘,` once activated. Because `LSUIElement` apps default to `.accessory` activation, `showSettingsWindow:` would silently no-op without the `.regular` flip in `openSettings`. The Dock icon flashes briefly while Settings is open and goes away when the window closes (observer in `installSettingsCloseObserverIfNeeded`).
- Code-signed ad-hoc (`CODE_SIGN_IDENTITY: "-"`). Fine for local dev. Won't notarize, won't open via Gatekeeper from a downloaded `.zip`.
- Default hotkey `⌃⌥⌘⇧G` is intentionally rare to avoid clashes; user rebinds in Settings via `KeyboardShortcuts.Recorder`.
- Anthropic dependency is pinned to `KeyboardShortcuts` 2.4.0 in `Package.resolved`. The Anthropic API itself is hand-rolled `URLSession` — no SDK.

## 6. Working alongside other agents in this repo

Treat this directory as a **shared workspace**. Multiple agents may be editing concurrently.

- **Don't run `xcodegen generate` or `xcodebuild` while another agent is mid-edit on `project.yml`, `Info.plist`, or any `*.swift` file.** Both write into `GAdd.xcodeproj/`, `build/`, and `.build/`. Concurrent runs corrupt derived data and leave a half-regenerated project.
- **Re-read every file immediately before you `Edit` it.** A read from earlier in your session may already be stale.
- **No global reformatting, no sweeping renames** unless the user explicitly asked. Cross-cutting churn destroys parallel diffs.
- **Don't touch `.claude/settings.local.json`.** That allowlist belongs to the user, not to agents.
- **`build/` and `.build/` are scratch.** Don't commit them. If you find a stale build, leave it — another agent may be inspecting the artifact.
- **Don't bump `Package.resolved`** unless the user asked. SwiftPM resolution races between agents will silently rewrite it.
- **Declare your file scope up front** in any plan so a parallel agent can avoid overlap.
- **Prefer additive edits** (new file, new function) to rewriting shared files when both options solve the task.

## 7. Things not yet built

So you don't reinvent or assume:

- No CI, no lint config. Test coverage is parser-only (`LocalParser`, `RRuleMapper`, `ParsedEvent`) — `CalendarService` (EKEventStore) and the SwiftUI/AppKit layers are untested.
- No analytics, no telemetry, no crash reporter.
- No caching of LLM responses — each keystroke past the local parser hits the network.
- No undo after save — the event lands in EventKit immediately.
- No multi-event parsing — `create_event` tool is constrained to a single event per turn.
- No localization — strings are English-only.
