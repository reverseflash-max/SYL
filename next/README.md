# SYL 2

A map of everyone in the book you're reading.

Open a book and you're looking at its people: who they are, where they belong
and what's between them. You add someone by typing a name. You never have to
type up what you've read.

## Adding a book

Type its name and tap it. The author, cover and chapters come from Open Library,
the series from Wikidata. Descriptions and character lists are never fetched:
they don't know how far you've read. Without a connection the name is enough.

## How people get on the map

| You do | SYL does |
| --- | --- |
| Type a name | Draws them and gives them a place |
| Type `thief, red hair, works for camon` | Draws the hood and the hair, adds Camon, connects them |
| Type `vin joins kelsier's crew and doesn't trust dockson` | Works out the people, the ties and the group. No symbols, no capitals |
| Photograph a page | Reads it on the phone and lists the names on it |
| Add the EPUB | Each time you finish a chapter, shows who was new in it. Never looks past it |
| Share a passage from another app | Finds the names in it |
| Paste, open or share a list of characters | Puts everyone on the map at once, with groups, first chapters and connections. Shows any line it couldn't read |

`ui/faces_page.dart` shows which words draw what, on a live face.

All of that runs on the phone, without AI or a connection.

## How it's put together

```
lib/core/   no Flutter widgets in here
  model.dart        Book, Person, Tie, Note, Library (one JSON document)
  understand.dart   reads a plain sentence: people, ties, groups, deaths
  cast_list.dart    reads a list of characters: tables, spreadsheets, notes
  names.dart        finds the names in running text
  book_text.dart    opens EPUB and text files, chapter by chapter
  looks.dart        turns words and a name into a portrait
  patchwork.dart    lays a whole cast out: one patch per group, never overlapping
  layout.dart       finds a newcomer the nearest free spot; nobody else moves
  cast.dart         the map now, or as it stood after an earlier chapter
  lookup.dart       finds a book by its name: author, cover, series, chapters
  store.dart        the only code that changes or saves data
  migrate.dart      turns notes from the first SYL 2 into people and ties
  year.dart         everyone you met in a year
  ai.dart           optional, off by default; answers only from the map
lib/ui/       screens
lib/platform/ text recognition, phone only
tools/import_syl1.py   converts an old SYL data folder into a backup
tools/draw_art.dart    draws the icons and store graphics with the app's own code
```

## Rules it keeps

- **You wrote it, so it can't spoil you.** Nothing you added is ever hidden.
  "Look back" replays the map chapter by chapter when you want to.
- **A crowd is shown as groups first.** From far away a big map shows each group
  with its leading faces (`ui/map_plan.dart`). Come closer and everyone steps
  out to their own place.
- **Nothing typed is lost, and every slip has an Undo.** Leaving a page halfway
  offers to go back to it (`KeepsWords`). Changes are grouped by `store.asOne`.
- **People stay where they are.** Someone new takes the nearest free spot.
  Anyone you drag stays put. "Tidy the map" is the only thing that rearranges
  everyone, and it can be undone.
- **A tie has a history.** When enemies become friends, the earlier chapter
  still shows them as enemies.
- **Every line can be told apart without colour.** Family is a double line,
  enemies a jagged one, service an arrow, love a heart, acquaintance dashes.
- **Saves can't be cut in half.** Each save is written beside the old file
  and then swapped in. A file that can't be read is kept, never overwritten.

## The look

Coloured paper and scissors. Each book is printed on its own colour, which
fills the screen. Shapes are cut, so corners are a little off. No shadows,
gradients, outlines or pills. Portraits are drawn in code from polygons
(`lib/ui/face.dart`); there are no image files and no generated pictures.

Type: Londrina Solid and Alegreya Sans, both under the SIL Open Font License.
The sample text of *Pride and Prejudice* is in the public domain.

## Working on it

```
flutter pub get
flutter test                       # people using the app on four screen sizes
flutter run -d chrome              # everything except photos and sharing
flutter test tools/draw_art.dart   # after changing the portraits
```

Every push that touches `next/` builds and publishes the
[syl2-latest](https://github.com/reverseflash-max/SYL/releases/tag/syl2-latest)
release, and runs `integration_test/` on an Android emulator.
