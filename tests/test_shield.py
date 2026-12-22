"""Tests for the spoiler shield in the PC tools. Run: python -m unittest discover tests"""

import contextlib
import io
import os
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

_TMP = tempfile.TemporaryDirectory()
os.environ.setdefault("SYL_DATA_DIR", _TMP.name)  # before syl_core is imported
sys.path.insert(0, str(Path(__file__).resolve().parent.parent))

import syl  # noqa: E402
import syl_ai  # noqa: E402
import syl_core as core  # noqa: E402


def run(*argv: str) -> str:
    out = io.StringIO()
    with contextlib.redirect_stdout(out):
        syl.main(list(argv))
    return out.getvalue()


class ShieldTests(unittest.TestCase):
    def setUp(self):
        for f in core.DATA_DIR.rglob("*.json"):
            f.unlink()
        core.save_books([{"id": "mistborn", "title": "Mistborn", "chapter": 5}, {"id": "lotr", "title": "LOTR"}])
        self.add("Vin", "Mistborn", 1, ["A thief", 1], ["Becomes a noble", 9])
        self.add("Kelsier", "Mistborn", 2, ["Trains Vin", 2])
        self.add("Elend", "Mistborn", 8, ["Meets Vin", 8])
        core.add_relationship("kelsier", "vin", "Mentor", chapter=2)
        core.add_relationship("kelsier", "vin", "Enemy", chapter=7)
        core.add_relationship("elend", "vin", "Friend")

    def add(self, name, book, chapter, *facts):
        e = core.new_entity(name, "Character", book=book, discovery_chapter=chapter)
        for text, ch in facts:
            core.add_fact(e, text, ch)
        core.save_entity(e)

    def test_each_book_has_its_own_chapter(self):
        self.assertEqual(core.cap_for({"book": "mistborn "}), 5)
        self.assertIsNone(core.cap_for({"book": "LOTR"}))
        core.save_settings({"spoiler_chapter": 3})
        self.assertEqual(core.cap_for({"book": "Mistborn"}), 5)
        self.assertEqual(core.cap_for({"book": "LOTR"}), 3)  # no chapter of its own
        self.assertEqual(core.cap_for({"book": None}), 3)

    def test_a_removed_book_keeps_its_shield(self):
        core.save_books([])
        core.save_settings({"removed_books": {"mistborn": 5}})
        self.assertEqual(core.cap_for({"book": "Mistborn"}), 5)

    def test_commands_hide_what_is_past_your_chapter(self):
        self.assertNotIn("Elend", run("list"))
        self.assertIn("1 more first appears past your chapter", run("list"))
        self.assertIn("Elend", run("list", "--all-chapters"))
        self.assertIn("Nothing matches", run("search", "noble"))
        shown = run("show", "Vin")
        self.assertIn("Mentor", shown)
        for spoiler in ("Elend", "Enemy", "noble"):
            self.assertNotIn(spoiler, shown)
        self.assertEqual(run("links").strip(), "Kelsier -> Mentor -> Vin (ch 2)")

    def test_lore_from_later_chapters_is_hidden(self):
        e = core.load_entity("vin")
        e["ai_lore_enhancement"].update(description="d", biography="She rises", spoiler_limit_chapter=9)
        core.save_entity(e)
        self.assertNotIn("She rises", run("show", "Vin"))
        self.assertIn("She rises", run("show", "Vin", "--all-chapters"))

    def test_wikidata_waits_until_the_book_is_finished(self):
        e = core.load_entity("vin")
        e["external_data"].update(wikidata_id="Q1", description="empress", aliases=["Heir of the Survivor"])
        core.save_entity(e)
        self.assertNotIn("empress", run("show", "Vin"))
        self.assertNotIn("Survivor", run("show", "Vin"))
        self.assertIn("empress", run("show", "Vin", "--all-chapters"))
        for part in ("empress", "heir"):
            self.assertIn("Nothing matches", run("search", part))
        self.assertIn("Vin", run("search", "heir of the survivor"))
        core.save_books([{"id": "mistborn", "title": "Mistborn", "chapter": 40, "status": "finished"}])
        self.assertIn("empress", run("show", "Vin"))
        self.assertIn("Vin", run("search", "heir"))

    def test_the_ai_only_gets_what_you_have_reached(self):
        prompts = []

        def chat(base, model, system, user, **_):
            prompts.append(user)
            return '{"description": "d", "biography": "b", "tags": []}'

        with mock.patch.object(syl_ai, "pick_model", return_value="m"), mock.patch.object(syl_ai, "chat", chat):
            run("lore", "--all")
            self.assertEqual(len(prompts), 2)  # not Elend
            for spoiler in ("Elend", "noble", "Enemy"):
                self.assertNotIn(spoiler, "\n".join(prompts))
            prompts.clear()
            run("lore", "Vin", "--all-chapters")
            self.assertIn("noble", prompts[0])

    def test_settings_moves_the_current_books_chapter(self):
        run("settings", "--book", "Mistborn", "--chapter", "8")
        self.assertEqual(core.load_books()[0]["chapter"], 8)
        self.assertIn("Elend", run("list"))

    def test_names_that_count_as_a_mention(self):
        def named(name, type_="Character"):
            return core.mention_names(core.new_entity(name, type_))
        self.assertEqual(named("The One Ring", "Item"), ["The One Ring"])
        self.assertEqual(named("Minas Tirith", "Location"), ["Minas Tirith"])
        self.assertEqual(named("Lord Ruler"), ["Lord Ruler"])
        self.assertEqual(named("Samwise Gamgee"), ["Samwise Gamgee", "Samwise"])


if __name__ == "__main__":
    unittest.main()
