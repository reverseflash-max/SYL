#!/usr/bin/env python3
"""Turn an old SYL data folder into a backup the new app can import.

    python next/tools/import_syl1.py C:\\Users\\V\\SYL_Project\\data
    -> writes syl-import.json next to this script's working directory

Then copy syl-import.json to the phone (Drive, email, USB) and open
Settings > Import in the new app. Importing merges, so it is safe to repeat.

What moves across:
  books.json            books, chapter reached, rating, cover, finished date,
                        and the reading log (one entry per day)
  entities/*.json       Codex entries, and every captured fact as a note
                        in that entry's book and chapter
  relationships.json    each link becomes a note: "Galadriel, mentor of
                        Aragorn: She guides him"

What is left behind, on purpose:
  Wikidata descriptions and aliases ("King of Gondor") and AI biographies.
  Neither knows which chapter you're on, so both can spoil.

Only the standard library is used. The old folder is only read.
"""

from __future__ import annotations

import hashlib
import json
import re
import sys
import unicodedata
from datetime import datetime
from pathlib import Path

KINDS = {"character": "person", "location": "place", "item": "thing",
         "lore": "idea", "other": "thing"}
TITLES = {"lord", "lady", "king", "queen", "sir", "mr", "mrs", "ms", "master",
          "the", "captain", "prince", "princess", "uncle", "aunt", "old",
          "young", "saint", "st", "father", "mother", "dr", "doctor"}


def slug(text: str) -> str:
    t = unicodedata.normalize("NFKD", text).encode("ascii", "ignore").decode()
    s = re.sub(r"[^a-zA-Z0-9]+", "-", t).strip("-").lower()
    # Titles in other scripts ("Война и мир") have no ASCII letters left;
    # a short hash keeps every one distinct and stable between runs.
    h = hashlib.sha1(text.encode("utf-8")).hexdigest()[:8]
    if not s:
        return h
    return s if s.isascii() and t == text else f"{s}-{h}"


def read(path: Path, default):
    try:
        return json.loads(path.read_text(encoding="utf-8"))
    except (OSError, ValueError):
        return default


def as_int(v, default=None):
    if isinstance(v, bool):
        return default
    if isinstance(v, (int, float)):
        return int(v)
    if isinstance(v, str):
        m = re.search(r"\d+", v)
        return int(m.group()) if m else default
    return default


# When the old data has no date, use a fixed old one. Running the converter
# again then can't look "newer" than edits you've made in the app since.
UNDATED = "2000-01-01T00:00:00"


def iso(v) -> str:
    if isinstance(v, str):
        try:
            return datetime.fromisoformat(v.replace("Z", "")).isoformat()
        except ValueError:
            pass
    return UNDATED


def first_name(name: str) -> str | None:
    words = name.split()
    if len(words) < 2 or len(words[0]) < 3 or words[0].lower().strip(".") in TITLES:
        return None
    return words[0]


def convert(data: Path) -> dict:
    books_raw = read(data / "books.json", []) or []
    settings = read(data / "settings.json", {}) or {}
    books: dict[str, dict] = {}   # lowercased title -> new book
    events: list[dict] = []

    def ensure_book(title: str | None) -> dict:
        title = (title or "").strip() or "Notes without a book"
        key = title.lower()
        if key not in books:
            books[key] = {
                "id": "b_" + slug(title), "title": title, "author": "",
                "chapters": None, "series": None, "series_index": 1,
                "status": "reading", "ribbon": 0, "cover_url": None,
                "rating": None, "started_at": None, "finished_at": None,
                "last_opened_at": None, "added_at": iso(None),
            }
        return books[key]

    for raw in books_raw:
        if not isinstance(raw, dict) or not str(raw.get("title", "")).strip():
            continue
        b = ensure_book(str(raw["title"]))
        b["author"] = str(raw.get("author") or "")
        b["chapters"] = as_int(raw.get("total_chapters"))
        b["ribbon"] = as_int(raw.get("chapter"), 0) or 0
        b["status"] = {"want": "upNext", "finished": "finished"}.get(raw.get("status"), "reading")
        rating = raw.get("rating")
        if isinstance(rating, (int, float)) and not isinstance(rating, bool):
            b["rating"] = max(1, min(5, round(rating + 0.01)))
        if isinstance(raw.get("cover_id"), (int, float)):
            b["cover_url"] = f"https://covers.openlibrary.org/b/id/{int(raw['cover_id'])}-M.jpg"
        if raw.get("finished_at"):
            b["finished_at"] = f"{raw['finished_at']}T21:00:00"
        if b["status"] == "finished" and b["chapters"]:
            b["ribbon"] = b["chapters"]
        reached = 0
        for day in raw.get("reading_log") or []:
            if not isinstance(day, dict) or not day.get("date"):
                continue
            n = as_int(day.get("chapters"), 0) or 0
            if n <= 0 and day.get("marked"):
                n = 1
            if n <= 0:
                continue
            events.append({"book_id": b["id"], "from": reached, "to": reached + n,
                           "at": f"{day['date']}T21:00:00"})
            reached += n

    # The old per-book chapter, from settings, for books.json-less setups.
    current = settings.get("current_book")
    if current and settings.get("spoiler_chapter"):
        b = ensure_book(current)
        b["ribbon"] = max(b["ribbon"], as_int(settings["spoiler_chapter"], 0) or 0)

    deleted = read(data / "deleted.json", {}) or {}
    gone_entities = set((deleted.get("entities") or {}).keys())
    gone_facts = set((deleted.get("facts") or {}).keys())
    gone_links = set((deleted.get("relationships") or {}).keys())

    entries, notes = [], []
    by_old_id: dict[str, dict] = {}
    files = sorted((data / "entities").glob("*.json")) if (data / "entities").is_dir() else []
    for f in files:
        raw = read(f, None)
        if not isinstance(raw, dict) or not raw.get("name"):
            continue
        if str(raw.get("id") or f.stem) in gone_entities:
            continue
        b = ensure_book(raw.get("book"))
        name = str(raw["name"]).strip()
        alias = first_name(name) if KINDS.get(str(raw.get("type", "")).lower()) == "person" else None
        e = {
            "id": "e_" + slug(str(raw.get("id") or name)),
            "world": "book:" + b["id"],
            "name": name,
            "kind": KINDS.get(str(raw.get("type", "")).lower(), "thing"),
            "aliases": [alias] if alias else [],
            "book_id": b["id"],
            "chapter": as_int(raw.get("discovery_chapter"), 1) or 1,
            "pinned_note_id": None,
            "edited_at": iso((raw.get("metadata") or {}).get("last_updated")),
        }
        entries.append(e)
        by_old_id[str(raw.get("id") or f.stem)] = e
        names = [name] + e["aliases"]
        for fact in raw.get("user_captured_facts") or []:
            if not isinstance(fact, dict) or not str(fact.get("text", "")).strip():
                continue
            if fact.get("id") in gone_facts:
                continue
            text = str(fact["text"]).strip()
            # A fact filed under Aragorn may just say "He drew his sword".
            # Name him, so the note still links to him on its own.
            if not any(n in text for n in names):
                text = f"{name}: {text}"
            ch = as_int(fact.get("chapter"), e["chapter"]) or 1
            notes.append({
                "id": "n_" + slug(str(fact.get("id") or f"{e['id']}-{len(notes)}")),
                "book_id": b["id"], "chapter": ch, "text": text,
                "created_at": iso(fact.get("timestamp")),
                "edited_at": iso(fact.get("timestamp")),
            })

    for i, r in enumerate(read(data / "relationships.json", []) or []):
        if not isinstance(r, dict):
            continue
        a, t = by_old_id.get(str(r.get("source"))), by_old_id.get(str(r.get("target")))
        if not a or not t:
            continue
        if f"{r.get('source')}|{r.get('target')}|{str(r.get('type') or '').strip().lower()}" in gone_links:
            continue
        kind = str(r.get("type") or "linked to").strip().lower()
        # "Galadriel, mentor of Aragorn", but "Darrow lives in Lykos".
        text = (f"{a['name']}, {kind} of {t['name']}" if " " not in kind
                else f"{a['name']} {kind} {t['name']}")
        if str(r.get("description") or "").strip():
            text += f": {str(r['description']).strip()}"
        ch = as_int(r.get("chapter"), max(a["chapter"], t["chapter"])) or 1
        notes.append({
            "id": f"n_link_{i}_{slug(a['name'])}_{slug(t['name'])}",
            "book_id": a["book_id"], "chapter": ch, "text": text,
            "created_at": iso(r.get("created_at")), "edited_at": iso(r.get("created_at")),
        })

    # Every book has seen at least the chapters its notes are about.
    for b in books.values():
        top = max([n["chapter"] for n in notes if n["book_id"] == b["id"]] or [0])
        if b["status"] != "finished" and top > b["ribbon"]:
            b["ribbon"] = top

    return {
        "app": "syl", "schema": 1, "saved_at": datetime.now().replace(microsecond=0).isoformat(),
        "settings": {"theme": "system", "year_goal": 12, "ai_enabled": False,
                     "ai_url": "", "ai_model": ""},
        "books": list(books.values()), "notes": notes, "entries": entries,
        "events": events, "deleted": {},
    }


def main() -> None:
    if len(sys.argv) < 2:
        print(__doc__)
        sys.exit(1)
    data = Path(sys.argv[1])
    if not data.is_dir():
        sys.exit(f"Not a folder: {data}")
    out = Path(sys.argv[2]) if len(sys.argv) > 2 else Path("syl-import.json")
    doc = convert(data)
    out.write_text(json.dumps(doc, indent=1, ensure_ascii=False), encoding="utf-8")
    print(f"Wrote {out}: {len(doc['books'])} books, {len(doc['entries'])} entries, "
          f"{len(doc['notes'])} notes, {len(doc['events'])} reading days.")


if __name__ == "__main__":
    main()
