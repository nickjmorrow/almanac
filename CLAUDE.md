# Almanac

This repo is public: tests, fixtures, sample data, docs and comments must be generic, with no personal data (real names, personal media or reading lists, calendars, health, money, machine names).

- Layout, setup and build commands: `README.md`. Machine-specific values (device ids, hosts) and private context: the gitignored `CLAUDE.local.md`.
- Tests: `cd AlmanacKit && swift test`. The card images in `AlmanacKit/Sources/AlmanacKit/Tarot/Resources/Cards/` are gitignored; `everyCardHasArtWhenArtIsInstalled` only checks art when it is present.
- Before calling a change done, run `scripts/check` (SwiftLint, AlmanacKit tests, unsigned iOS Simulator build of app and widget; CI runs the same script). `scripts/check --fast` is lint only. Rules: `.swiftlint.yml` (tests may force-cast: `AlmanacKit/Tests/.swiftlint.yml`) and `.swiftformat`; the format check is off until the pending work is formatted, so don't run `swiftformat .` over the repo yet.
