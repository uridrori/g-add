# GAdd

macOS menu-bar quick-add for Apple Calendar. Natural language in, event out.

Press a global hotkey, type `lunch with sam tomorrow 1pm for 90min`, hit ⏎. Done.

## Features

- Global hotkey opens a floating quick-add popup from anywhere.
- Local parser handles dates, times, durations, and all-day events offline.
- Optional Claude Haiku fallback for fuzzy or recurring phrases (`every other tuesday`, `weekdays at 9`).
- Anthropic API key stored in macOS Keychain. Only sent when the local parser fails.
- Writes to any of your writable EventKit calendars (iCloud, Google via Calendar.app, local, …).
- Recurring events via RFC 5545 RRULE → native `EKRecurrenceRule`.
- Lives in the menu bar only (`LSUIElement`); no Dock icon, no window clutter.

## Requirements

- macOS 14 (Sonoma) or later
- Xcode 15+ command-line tools
- [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`)
- *(Optional)* Anthropic API key (`sk-ant-…`) for the LLM fallback

## Build & run

```bash
brew install xcodegen
xcodegen generate
xcodebuild -project GAdd.xcodeproj -scheme GAdd -configuration Debug \
  -derivedDataPath build -destination 'platform=macOS' build
open build/Build/Products/Debug/GAdd.app
```

## First run

1. Grant Calendars access when macOS prompts (the app needs full-access EventKit to write events).
2. Click the menu-bar `calendar.badge.plus` icon → **Settings…** (or press `⌘,`).
3. Pick a default calendar.
4. *(Optional)* Toggle **Use Claude (Haiku) when local parser is unsure** and paste your `sk-ant-…` key.

If the TCC prompt was missed, re-grant via **System Settings → Privacy & Security → Calendars**.

## Use

- Default hotkey: `⌃⌥⌘⇧G` (rebind in Settings).
- Type the event in plain English. A live preview shows the parsed title, time range, and source (`local` or `AI`).
- `⏎` saves to the selected calendar. `Esc` cancels.

Examples that work locally:
- `dentist friday 3pm`
- `gym tomorrow 7am for 45min`
- `birthday party saturday`

Examples that fall through to Claude (if enabled):
- `weekdays standup 9:30am`
- `every other tuesday review with priya 4pm for 30 min`
- `lunch with sam next thursday after the team offsite`

## Privacy

- API key sits in the macOS Keychain (`com.uri.gadd.anthropic`). Never written to disk in plaintext.
- The local parser runs entirely on-device. Claude is only called when the local parser cannot resolve a date — and only if you opted in.
- Calendar writes go directly to EventKit. No analytics, no telemetry.

## Project layout

```
GAdd/
├── GAddApp.swift           # @main shell, Settings scene
├── AppDelegate.swift       # Status item + global hotkey wiring
├── Info.plist              # Bundle config, Calendars usage strings
├── Calendar/               # EventKit access, RRULE → EKRecurrenceRule
├── Parsing/                # LocalParser, LLMParser, ParsedEvent model
├── Popup/                  # NSPanel + SwiftUI quick-add UI + view model
├── Settings/               # SwiftUI settings form
└── Util/                   # AppPrefs, KeychainHelper, hotkey name
```

Project file is generated from `project.yml` by XcodeGen — edit the YAML, re-run `xcodegen generate`.
