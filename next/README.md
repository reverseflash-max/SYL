# SYL 2

SYL rebuilt from a blank page. Same purpose (a spoiler-safe companion for
long books), new structure, new interface.

**The idea in one line:** you jot one line whenever something happens, and
everything else (the Codex of people, places and things, the recap, the
reading log) builds itself from those lines.

## How it's put together

```
lib/core/   no Flutter UI in here; all of it is unit tested
  model.dart     Book, Note, Entry, ReadEvent, Settings, Library (one JSON document)
  mentions.dart  finds names in notes; links are never stored, always found
  shield.dart    Lens: the world as you know it at your ribbon. Every screen
                 and the AI read notes only through a Lens.
  stats.dart     reading log derived from ribbon moves (a night ends at 4 AM)
  ai.dart        optional, grounded: answers must cite notes; uncited
                 sentences and names the notes never mention are dropped
  store.dart     the only code that changes or saves data; atomic saves,
                 merge-on-import with tombstones
  sample.dart    a sample library for first launch and the web preview
lib/ui/     screens: shelf, book (margin + codex + composer), entry, year,
            settings, add/edit book, and the sheets
tools/import_syl1.py   converts an old SYL data folder into a backup to import
```

## The rules it keeps

- Notes are the only thing you type. Entries come from names (`@Name` the
  first time, then SYL spots the name on its own).
- Nothing reaches the screen or the AI without going through a `Lens`.
- No outside data that can't be placed in a chapter. That's why Wikidata is
  gone, and Open Library is used only for titles, authors and covers.
- AI is optional and off by default. The app is complete without it.
- One file on the phone; export and import merge, so no sync server is needed.

## Running it

```
cd next
flutter pub get
flutter test
flutter run                                     # a phone or emulator
flutter build web --no-web-resources-cdn        # preview; opens on the sample library
```

APKs are built by `.github/workflows/syl2-apk.yml` and published as the
`syl2-latest` release. The app id is `app.syl.next`, so it installs beside the
first SYL app and doesn't touch its data or its `apk-latest` release.

## Bringing your old library across

```
python next/tools/import_syl1.py C:\Users\V\SYL_Project\data
```

That writes `syl-import.json`. Put it on the phone and use Settings > Import.
Wikidata descriptions, Wikidata aliases and AI biographies are left behind on
purpose, because none of them know which chapter you're on.

Fonts: Fraunces and Inter, both SIL Open Font License (`assets/fonts/`).
