"""Test of build_site.py on a small sample: python3 .github/scripts/test_build_site.py"""

import json
import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import build_site  # noqa: E402

PAGE = "<a>go</a><!--build--><!--/build--><!--count--><!--/count--><!--news--><!--/news-->"


class BuildSiteTest(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        self.write("repo/site/index.html", PAGE)
        self.write("repo/data/monsters.csv", "id\na\nb\n")
        self.write("repo/data/campaign_levels.csv", "id,region\n1,x\n2,x\n3,y\n")
        self.write("repo/data/events.csv", "id,screen\nwell,well\nlimited,\n")
        strings = "keys,fr\nui.letter.kind.new,Nouveau\nui.letter.kind.fixed,Corrigé\n"
        for day in range(1, 8):
            strings += f'notes.n{day},"Note {day}, <script>x</script>"\n'
            self.write(f"repo/data/patch_notes/2026-12-0{day}_n{day}.csv",
                       f"id,date,kind,text_key\nn{day},2026-12-0{day},new,notes.n{day}\n")
        self.write("repo/data/i18n/strings.csv", strings)

    def write(self, name, text):
        path = self.root / name
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(text, encoding="utf-8")
        return path

    def build(self, *published):
        build_site.build(self.root / "repo", self.root / "out", *published)
        return (self.root / "out/index.html").read_text(encoding="utf-8")

    def test_the_last_five_days_escaped_and_counted(self):
        page = self.build()
        self.assertIn("7 décembre 2026", page)
        self.assertIn("Note 3,", page)
        self.assertNotIn("Note 2,", page)
        self.assertNotIn("<script>", page)
        self.assertIn("&lt;script&gt;", page)
        self.assertIn("Déjà 2 Mythlings, 2 régions et 1 événements.", page)
        self.assertNotIn('class="build"', page)
        self.assertIn("<a>go</a>", page)

    def test_the_published_build_or_nothing(self):
        version = self.write("version.json", json.dumps({"version": "0.4.2"}))
        release = self.write("release.json", json.dumps({"assets": [
            {"name": build_site.APK, "size": 31_400_000, "updatedAt": "2026-12-01T10:00:00Z"}]}))
        self.assertIn("Version 0.4.2 · 1er décembre 2026 · 31 Mo", self.build(version, release))
        self.assertNotIn('class="build"', self.build(self.root / "missing.json", release))
        self.assertNotIn('class="build"', self.build(version, self.write("bad.json", "not json")))


if __name__ == "__main__":
    unittest.main()
