# SYL

A spoiler-aware reading companion for fantasy books. You note what you learn about characters, places and items as you read, chapter by chapter. SYL keeps it organised, links it together, pulls extra details from Wikidata, and can have the AI model on your PC write short lore from your notes, without spoiling anything past your chapter.

The project has two parts that share one data folder:

- `mobile/` is the Flutter app (Windows desktop and Android).
- `syl.py` is a command line tool for the same library.

## Data

```
data/
  entities/<id>.json   one file per entry (id = Wikidata QID, or a slug like frodo-baggins)
  relationships.json   links between entries
  settings.json        current book, spoiler chapter, LM Studio address, sync settings
  deleted.json         what you deleted and when, so syncing can't bring it back
  _old_v1/             the pre-migration files, kept as a backup
```

The format is documented at the top of `syl_core.py`. The app and the CLI both read and write exactly this format.

On Windows the app uses `C:\Users\V\SYL_Project\data` directly, so the app and CLI see the same library. On a phone the app keeps its own copy in app storage. To bring the two together, see [Syncing phone and PC](#syncing-phone-and-pc).

## The spoiler shield

Set your book and the chapter you've reached (the app's Books tab, or `python syl.py settings --chapter 7`). Facts and links from later chapters are then hidden in every view and are never sent to the AI. So are entries that first appear later (the app counts them but never names them) and AI lore that was written from later chapters.

Each book has its own chapter, and the PC commands use the same one as the app. For a book with no chapter set, they fall back to the general one from `settings`. Add `--all-chapters` to a command to look past the shield. Removing a book from the app keeps its entries and their shield.

Wikidata's description and other names cover the whole story, so an entry keeps them behind a tap until you mark its book finished. Until then, search only finds an entry by another name if you type all of it.

## Reading log

Each time you move a book's chapter forward, SYL notes the day in that book's `reading_log` (in `data/books.json`). Moving back takes it off again, so an undo leaves nothing behind. **I read today** at the top of the Books tab counts a day even when you didn't finish a chapter. Marking a book finished saves the day you finished it.

From this log, the Books tab shows your streak and this week. One missed day keeps the streak going, but two missed days in a row end it. Tap the card to open the stats page. It shows your goal for the year, the days you read, chapters and books finished by week, month, year or all time, and a calendar with a cover on each day you read. A sync combines the reading logs from the phone and the PC, so a day read on either one counts.

## AI (LM Studio on your PC)

1. In LM Studio, load a model, open the Developer tab and start the server (port 1234).
2. PC: nothing else to do. `python syl.py ai-check` confirms the connection.
3. Phone: run `python syl.py serve` on the PC (see [Syncing phone and PC](#syncing-phone-and-pc)). In the app's Reading tab, set the LM Studio address to the **same address** `serve` prints, e.g. `http://192.168.1.20:8765`. The sync server passes AI requests on to LM Studio on the PC, so LM Studio itself never has to be opened to the network.

If LM Studio isn't on port 1234 (its Local Model API page shows the Base URL), tell SYL once with `python syl.py settings --lm-url http://127.0.0.1:<port>`.

The AI only sees your notes up to the spoiler chapter. It is told to ignore anything it already knows about the book, write only from those notes, and never invent events. SYL uses whichever model is loaded, unless you name one in settings.

## Syncing phone and PC

1. On the PC run `python syl.py serve`. It prints an address (like `http://192.168.1.20:8765`) and a 6-digit pairing code. Allow Python through Windows Firewall if Windows asks.
2. On the phone, open the Reading tab, go to **Sync with your PC**, and enter the address and code. Then tap **Sync now**. Both devices must be on the same Wi-Fi.

A sync merges both ways. You end up with every entry, fact and link from both devices on both of them. When the same entry was edited on both, its name, type and book come from the newer edit, and facts from both are kept. Anything you deleted on either device is deleted on both, unless it was edited again after the delete. Before each sync, each side keeps a copy of its previous library in `data/_sync_backup/`.

The pairing code is kept in `settings.json`. To make a new one, run `python syl.py serve --new-code`.

## CLI

```
python syl.py list | show <name> | search <text> | stats
python syl.py new "Samwise Gamgee" --type Character --chapter 2 [--wikidata]
python syl.py fact Aragorn 7 "He drew his sword"
python syl.py fetch "Frodo Baggins"          # Wikidata: creates, or enriches without touching your facts
python syl.py import notes.txt               # text or JSON, see below
python syl.py link Galadriel Aragorn Mentor --desc "She guides him" --chapter 3
python syl.py links | mentions <name> | resolve "some text"
python syl.py lore Aragorn | lore --all | ai-check
python syl.py settings --book "The Lord of the Rings" --chapter 7
python syl.py serve [--port 8765] [--new-code]
```

Bulk import text format:

```
Galadriel: Elf
Chapter 1: She is from Lothlórien
2: She guards the One Ring
---
Aragorn: Character
Chapter 1: He is the heir to the throne
```

## Running the app

```
cd mobile
flutter pub get
flutter run -d windows        # or an Android device
flutter test
```

The Python sync tests run from the project root with `python -m unittest discover tests`.

### Design checks and screenshots

`mobile/test/design/design_check_test.dart` opens every screen on a normal and a small Android phone and fails on tap targets under 48dp, unlabelled buttons, text contrast under 4.5:1 (3:1 for large text), text under 11sp, or text that isn't in the app's font. It runs with the other tests. To also save every screen as a PNG plus a contact sheet:

```
cd mobile
SYL_SHOTS=/tmp/syl-shots flutter test test/design/design_check_test.dart
```

The sample library it uses is `mobile/test/design/sample_library.dart`.

## Android APK

GitHub Actions builds the app on every push that changes `mobile/` and publishes it as the `apk-latest` release: open https://github.com/reverseflash-max/SYL/releases/tag/apk-latest on the phone and install `syl.apk`.

The APK is signed with the key in the repository secrets `SYL_KEYSTORE_BASE64` (the keystore file, base64) and `SYL_KEYSTORE_PASSWORD`. Keep a private backup of the keystore: a new key means the next update can't install over the old app.

## Credits

SYL is Vikram Pandian's project. The foundation of the app (the first
version of the Flutter app and the Python CLI) was built with Qwen 3.5.
Later work, including the phone and PC sync, the APK builds, the design and
the Books tab, was done with Claude, which is why Claude appears as a
co-author on those commits.

## License

MIT, see [LICENSE](LICENSE).
