# Google Play listing for SYL 2

Everything the Play Console asks for, ready to paste. Character limits are Google's.

## App details

| Field | Text |
| --- | --- |
| App name (30) | SYL: spoiler-safe book notes |
| Short description (80) | Jot a line as you read. SYL builds your Codex and never spoils what's next. |
| Category | Books & Reference |
| Tags | Reading, Notes, Books |
| Contact email | (your support address) |
| Privacy policy URL | https://github.com/reverseflash-max/SYL/blob/main/next/store/privacy.md |

## Full description (4000)

Long books have a lot of people in them. SYL remembers them for you, without ever spoiling what comes next.

**Jot a line, that's the whole job**
Whenever something happens, write one line: "Strider is really Aragorn, a ranger." SYL pins it to the chapter you're on. Put @ before a new name the first time, and from then on SYL spots that name in every note by itself.

**A Codex that builds itself**
Every name you write becomes an entry: people, places, things and ideas. Tap any underlined name to see everything you know about them, in chapter order, with the one line that sums them up and who they're most often with.

**"Who is this again?"**
Search names, other names and your notes from anywhere in the book. The answer is your own words.

**Spoiler-safe by design**
A ribbon marks your chapter. Notes past it are folded away until you get there: rereads, series and moving back are all handled. SYL brings in nothing from the internet that could give the plot away.

**Previously…**
Come back after a day away and SYL shows where you left off: your last notes and the people you'll need.

**A reading log you never have to fill in**
Moving to the next chapter is the log. See the nights you read, your year at a glance, and your goal for the year. No streaks to lose.

**Series that remember**
Books in a series share one Codex, so book two starts knowing book one, and a reread of book one never shows notes from book two.

**Yours, on your phone**
No account, no ads, no tracking. Back up to a file and import it on any phone; imports merge, so nothing is lost.

**Optional AI that has to show its sources**
Off by default. Switch it on with your own server (LM Studio, Ollama, or a cloud key) to ask questions about your notes. Every sentence must cite your notes, and SYL removes any that don't.

Two themes: Ink for reading in bed, Paper for daylight.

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
| Is data encrypted in transit? | Yes (Open Library over HTTPS; the AI server is the user's choice) |
| Can users ask for data to be deleted? | Data never leaves the device; uninstalling deletes it |
| Ads | No ads |
| Target audience | 13 and over |
| Content rating | Everyone (no user-to-user content, no purchases) |

Note for the form: book searches send the typed title to Open Library, and the optional AI sends notes to a server the user configures. Neither is collected by the developer, which is why both answers above are "No".

## Release

1. Download `syl2.aab` from the [syl2-latest release](https://github.com/reverseflash-max/SYL/releases/tag/syl2-latest).
2. Play Console > Create app > fill in the fields above.
3. Use Play App Signing and upload `syl2.aab`. It is signed with the SYL upload key from the repository secrets, so keep that keystore safe: every future update must be signed with it.
4. Start with an internal testing track, install it from Play on your phone, then promote to production.
