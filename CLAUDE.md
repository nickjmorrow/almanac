# Almanac

This repo is public: tests, fixtures, sample data, docs and comments must be generic, with no personal data (real names, personal media or reading lists, calendars, health, money, machine names).

- Layout, setup and build commands: `README.md`. Machine-specific values (device ids, hosts) and private context: the gitignored `CLAUDE.local.md`.
- Tests: `cd AlmanacKit && swift test`. The card images in `AlmanacKit/Sources/AlmanacKit/Tarot/Resources/Cards/` are gitignored; `everyCardHasArtWhenArtIsInstalled` only checks art when it is present.
