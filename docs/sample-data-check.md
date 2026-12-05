# Checking that no sample event reached a real calendar

A `-sample` launch shows made-up events (`Almanac/SampleData.swift`). It never writes them: adding or editing shows a banner, and deleting only drops the made-up event from the cache (`AppModel.add`, `update`, `delete`). This check confirms, read-only, that none of them is in a real calendar.

1. List the sample titles:

   ```bash
   scripts/sample-titles
   ```

2. For each title, search every calendar Almanac reads, over the whole range it loads (60 days back to 400 days ahead, or the whole year for any year opened in the year view). Use any read-only search, for example the Google Calendar connector's `search_events` with the title as a full-text query and the date range as bounds, once per calendar. Search the locations too (`The Tavern`, `Corner Bistro`) and the names on their own, since a sample event could have been copied and renamed.

3. Count a hit only when its title is exactly a sample title. A full-text search also returns real events that merely contain the words (a real review whose notes say "design"); open those and confirm they are the user's own before ruling them out.

4. If any sample event is found, list it (title, date, calendar) and ask the calendar's owner before deleting anything. The check itself never changes a calendar.

Last run, 2026-12-05: four calendars, the loaded range, every title above plus the locations: 0 sample events found.
