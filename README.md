# Almanac

<img src="Almanac/Assets.xcassets/AppIcon.appiconset/icon_256x256.png" width="96" align="right" alt="Almanac app icon">

A calendar app for iPhone and Mac that sits on top of the Google Calendar account already on your device. Type events in plain English, see each day's weather, moon phase and tarot card alongside your schedule, and let Claude color uncategorized events for you.

## What it does

- **Natural-language entry.** Type `dinner with Priya fri 7pm at Bistro` and a live preview shows the parsed title, date, time, location, calendar (`/work`), recurrence (`every other tue`, `2nd friday of every month`, `until 2/5`), date ranges (`mon to wed`) and alert (`remind me 1h before`). The parser runs on device on every keystroke, and keeps a local log of what was typed and how it was read so misreadings can become tests.
- **Four views.** An agenda list with a week strip that pulls down into a month, a day view, a week grid, and a continuously scrolling month. On the iPhone a sideways swipe turns the page in every view (a day, a week or a month at a time), and tapping the month in the title jumps to another month. One target serves iPhone (portrait and landscape) and Mac.
- **Weather, moon and tarot per day.** A 10-day WeatherKit forecast, the moon phase computed from the synodic month, and the day's card drawn in a companion tarot app.
- **Automatic event colors.** Events without a Google color are sorted into your own categories (Social, Professional, Health and so on) by Claude. Manual overrides and per-calendar pins take precedence, and the results sync between Mac and iPhone through iCloud.
- **Widgets.** A medium "Today" widget (date, forecast, moon, card and what's next) and a small "Next" widget, on the iPhone home screen and the Mac desktop.
- **Offline-first.** Synced events, colors and forecasts live in a JSON cache in a shared App Group, so the app and widgets open instantly and the iPhone refreshes in the background.

## How it works

```
Google account (system Internet Accounts)
        │ EventKit
        ▼
┌──────────────────── AlmanacKit (Swift package) ─────────────────────┐
│ EventKitSource → ColorEngine ← ClaudeClassifier (claude CLI, Mac)   │
│ EventParser, Recurrence      ColoringSync (iCloud key-value store)  │
│ DayLayout, Agenda            WeatherProvider (WeatherKit)           │
│ MoonPhase, TarotDeck         CacheStore (App Group cache.json)      │
│ WidgetModel, Look                                                   │
└─────────────────────────────────────────────────────────────────────┘
        │                                   │
        ▼                                   ▼
 Almanac (SwiftUI app, iOS + macOS)   AlmanacWidget (WidgetKit extension)
```

- **AlmanacKit** holds all the logic and has no UI beyond the theme. It reads and writes Google calendars through EventKit (there is no Google API client), decides each event's color, parses the input bar, lays out overlapping events into columns, and writes everything the widgets need into a shared cache.
- **Coloring** follows a fixed order: the event's Google color, then your manual override, then a calendar pin, then Claude's cached answer, then the calendar's own color. Only the Mac runs Claude, through the `claude` CLI and your existing Claude login, in batches of 40 events with your earlier choices as examples. Categories, overrides and answers reach the iPhone through iCloud key-value storage.
- **Tarot draws** are read from the companion tarot app's App Group on the iPhone and mirrored to the Mac through iCloud. Without that app, the tarot slot simply stays empty.
- **Almanac** is a thin SwiftUI layer over `AppModel`, which loads the cache, runs syncs and schedules background refresh on iOS.
- **AlmanacWidget** turns the cache into rows through `WidgetModel`, so the widget views stay simple.

## Tech stack

Swift 6, SwiftUI, WidgetKit, EventKit, WeatherKit, BackgroundTasks, iCloud key-value storage, Swift Testing, XcodeGen. Optional: the Claude Code CLI for auto-coloring.

## Getting started

### Requirements

- macOS 26 with Xcode 26 (Swift 6.2 or later); the app targets iOS 26 and macOS 26
- [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`)
- An Apple Developer account, for WeatherKit and App Groups
- Optional: the [Claude Code](https://docs.anthropic.com/en/docs/claude-code) CLI, logged in, for auto-coloring on the Mac

### Configure

1. Copy `.env.example` to `.env` and set `DEVELOPMENT_TEAM` to your team ID (`generate.sh` reads it; `.env` is gitignored). In `project.yml`, change `bundleIdPrefix` and the bundle identifiers to your own, and update the App Group identifiers to match in `project.yml`, `AlmanacKit/Sources/AlmanacKit/Store/CacheStore.swift` and the `.entitlements` files.
2. At developer.apple.com, enable WeatherKit under App Services for the app's App ID (the Xcode capability alone isn't enough).
3. Add your Google account to the device: System Settings → Internet Accounts on the Mac, Settings → Calendar → Accounts on the iPhone.

### Build and run

```bash
./generate.sh
open Almanac.xcodeproj
```

Run the `Almanac` scheme on a Mac or iPhone and allow full calendar access. Calendars outside the Google account start hidden (Settings → Calendars).

To try it without a calendar account, launch with the `-sample` argument (Edit Scheme → Run → Arguments) to see fictional data. A sample launch never writes to a calendar; [docs/sample-data-check.md](docs/sample-data-check.md) says how to confirm none of its events is in a real one.

From the command line:

```bash
# Mac: shared-ui's install script (its build step is scripts/install-mac.conf). A running copy is never quit or
# replaced: the build is staged beside it and the app loads it by itself (LiveReload) once idle.
scripts/install-mac [Release|Debug]

# iPhone (find the id with `xcrun devicectl list devices`)
xcodebuild -project Almanac.xcodeproj -scheme Almanac -configuration Release \
  -destination 'id=<iphone-id>' -allowProvisioningUpdates -derivedDataPath build build
xcrun devicectl device install app --device <iphone-id> build/Build/Products/Release-iphoneos/Almanac.app
```

The Mac app is not sandboxed so it can run the `claude` CLI, which it looks for in `/opt/homebrew/bin`, `/usr/local/bin`, `~/.local/bin` and `~/.claude/local`.

### Tarot card art

The card names, keywords and meanings ship in `cards.json`, but **the card images are not included**: the deck's artwork is copyrighted. The app shows a card's image only when `AlmanacKit/Sources/AlmanacKit/Tarot/Resources/Cards/<card-id>.jpg` exists (for example `the-fool.jpg`); otherwise the art is left out and the day sheet shows the card's name, keywords and meaning. See the README in that folder.

## Tests

```bash
cd AlmanacKit && swift test
```

100 tests (Swift Testing) across 12 files, all in the package and runnable without Xcode or a device:

- `EventParserTests` (44): dates, times, ranges, all-day events, locations, calendar hints, recurrence and alerts
- `ColorEngineTests`, `ClaudeClassifierTests`, `ColoringSyncTests`: color precedence, the Claude prompt and reply parsing (with a stubbed CLI), and iCloud merge rules
- `EventKitMappingTests`, `DayLayoutTests`, `AgendaTests`, `ColumnPagingTests`: EventKit mapping, overlap columns, multi-day agenda grouping and one-page-per-swipe paging
- `WidgetModelTests`, `CacheTests`, `MoonPhaseTests`, `TarotTests`, `ThemeTests`

`everyCardHasArtWhenArtIsInstalled` only checks images when card art is present.

## Project layout

```
Almanac/          SwiftUI app (iPhone and Mac from one target): AppModel, views, sample data
AlmanacWidget/    WidgetKit extension: Today (medium) and Next (small)
AlmanacKit/       Swift package with all the logic and its tests
  Sources/AlmanacKit/
    Calendar/     EventKit reading and writing
    Coloring/     ColorEngine and ClaudeClassifier
    Layout/       Day columns and agenda grouping
    Parser/       Natural-language event parser and recurrence rules
    Store/        App Group cache and iCloud coloring sync
    Moon/ Tarot/ Weather/
design/icon/      App icon source (SVG) and its generator spec
project.yml       XcodeGen spec; the .xcodeproj is generated, not committed
CLAUDE.md         Notes for AI coding agents working in this repo
```

## Notes

- Calendars named Holiday Off, PTO and Vacation keep their own color and aren't auto-colored (configurable in Settings).
- Alerts come from the system calendar; Almanac schedules no notifications of its own.

## License

See [LICENSE](LICENSE).
