# Almanac

A calendar for iPhone and Mac that sits on top of Google Calendar (through the Google account added to the device): type events in plain English, see each day's weather, moon and tarot card, and let Claude color events by category.

## Layout

- `AlmanacKit/`: Swift package with all the logic (parser, moon, layout, EventKit, Claude, cache, color sync, weather, tarot, widget model, theme). Tests: `cd AlmanacKit && swift test`.
- `Almanac/`: the SwiftUI app (iPhone and Mac from one target).
- `AlmanacWidget/`: the medium widget (iPhone home screen and Mac desktop).
- `project.yml`: XcodeGen spec; the `.xcodeproj` is generated and not committed.

## Setup

1. Add the Google account to the device: System Settings → Internet Accounts (Mac), Settings → Calendar → Accounts (iPhone). Almanac reads and writes it through EventKit; there is no Google API client.
2. Open Almanac and allow full calendar access. Calendars outside the Google account start hidden (Settings → Calendars).
3. Auto-coloring runs on the Mac through the `claude` CLI (Homebrew or ~/.local/bin), logged in with your Claude account; no API key. Categories, overrides and Claude's answers sync to the iPhone through iCloud. The Mac app is not sandboxed so it can run the CLI.
4. WeatherKit must be ticked under App Services for the `com.nicholai.almanac` App ID at developer.apple.com (the capability alone isn't enough).

## Build and install

```bash
xcodegen generate
```

iPhone:

```bash
xcodebuild -project Almanac.xcodeproj -scheme Almanac -configuration Release -destination 'id=<iphone-id>' -allowProvisioningUpdates -derivedDataPath build build
xcrun devicectl device install app --device <iphone-id> build/Build/Products/Release-iphoneos/Almanac.app
```

Mac:

```bash
xcodebuild -project Almanac.xcodeproj -scheme Almanac -configuration Release -destination 'platform=macOS' -allowProvisioningUpdates -derivedDataPath build build
ditto build/Build/Products/Release/Almanac.app /Applications/Almanac.app && open /Applications/Almanac.app
```

Launch with `-sample` to see fictional data without signing in.

## Notes

- Tarot draws come from the Tarot app's App Group (`group.com.nicholai.tarot`) on the iPhone and reach the Mac through iCloud key-value storage, so the Mac shows cards after the iPhone app has opened once.
- Calendars named Holiday Off, PTO and Vacation keep their own color and aren't auto-colored (change in Settings).
- Alerts come from the system calendar; Almanac schedules none.
