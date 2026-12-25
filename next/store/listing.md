# Google Play listing for SYL 2

Everything the Play Console asks for, ready to paste. Character limits are Google's.

## App details

| Field | Text |
| --- | --- |
| App name (30) | SYL: book character map |
| Short description (80) | Who is this again? A map of everyone in the book you're reading. |
| Category | Books & Reference |
| Tags | Reading, Notes, Books |
| Contact email | (your support address) |
| Privacy policy URL | https://github.com/reverseflash-max/SYL/blob/main/next/store/privacy.md |

## Full description (4000)

Long books have a lot of people in them. SYL puts them on a map, with faces.

**Start with the title**
Type the name of a book and tap it. The author, cover, series and chapters come with it. No plot, no character lists, so no spoilers.

**Open a book, see everyone**
Who they are, which side they're on, who they love, who they work for and who they can't stand. Tap a face and the rest steps back. When the cast gets big, step away to see the groups and come closer to see everyone.

**Adding someone takes a name**
Type "Vin" and she's on the map. Type "street thief, red hair, works for Camon" and her portrait gets a hood and red hair, Camon is added too, and the two are connected.

**Or let SYL find them**
- Photograph the page. SYL lists the names on it, and you tap the ones worth keeping.
- Add the EPUB. Each time you finish a chapter, SYL shows who was new in it. It never looks past where you are.
- Select a name in another app and send it over.

**People change sides**
When enemies become friends, say so. SYL remembers which chapter it happened in, and you can play the whole map back from chapter one.

**The story so far**
A contents page of your own: who turned up in each chapter, what changed, what you noted.

**"Who is this again?"**
Search by name, or by what you do remember: "innkeeper".

**Everyone you met this year**
One group photo of every character you put on a map, wearing the colours of their books.

**Yours**
Your maps never leave your phone, and work offline. No account, no ads, no tracking. Back up to a file whenever you like.

**AI, only if you want it**
Off by default, and nothing above needs it. Connect your own server to ask questions about your map. SYL removes any sentence your map doesn't back up.

## Store graphics (in this folder)

| Asset | File | Size |
| --- | --- | --- |
| App icon | `icon-512.png` | 512 × 512 |
| Feature graphic | `feature-graphic.png` | 1024 × 500 |
| Phone screenshots | `screenshot-1.png` … `screenshot-6.png` | 1080 × 1920 |

## Data safety form

| Question | Answer |
| --- | --- |
| Does the app collect or share user data? | No |
| Is data encrypted in transit? | Yes for title lookups (HTTPS). The optional AI goes to a server the user sets up |
| Can users ask for data to be deleted? | Maps and notes never leave the device; uninstalling deletes them |
| Ads | No ads |
| Target audience | 13 and over |
| Content rating | Everyone (no user-to-user content, no purchases) |

Note for the form: the title typed while adding a book is sent to Open Library and Wikidata to look it up, tied to nobody. Check whether Google counts that as an "in-app search history" item that is processed only for the moment. the optional AI sends the map to a server the user configures. Page photos are read by ML Kit on the device; check Google's [ML Kit data disclosure](https://developers.google.com/ml-kit/android-data-disclosure) for the diagnostics it reports and declare those if the form asks.

## Release

1. Download `syl2.aab` from the [syl2-latest release](https://github.com/reverseflash-max/SYL/releases/tag/syl2-latest).
2. Play Console > Create app > fill in the fields above.
3. Use Play App Signing and upload `syl2.aab`. It is signed with the SYL upload key from the repository secrets, so keep that keystore safe: every future update must be signed with it.
4. Start with an internal testing track, install it from Play on your phone, then promote to production.
