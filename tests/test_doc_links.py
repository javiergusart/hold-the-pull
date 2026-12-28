from hashlib import sha256
from pathlib import Path
import re
import runpy
import subprocess
from types import SimpleNamespace
import unittest
from unittest.mock import patch
from urllib.parse import unquote, urlsplit

from PIL import Image


ROOT = Path(__file__).resolve().parents[1]


class DocumentationLinks(unittest.TestCase):
    def test_current_release_in_both_guides(self):
        manifest = (ROOT / "HoldThePull/HoldThePull_Camelot.toc").read_text(encoding="utf-8")
        version = re.search(r"^## Version: (\d+\.\d+\.\d+)$", manifest, re.M)[1]
        changelog = (ROOT / "CHANGELOG.md").read_text(encoding="utf-8")
        self.assertEqual(re.search(r"^## v(\S+)", changelog, re.M)[1], version)
        readme = (ROOT / "README.md").read_text(encoding="utf-8")
        draft = (ROOT / "docs/curseforge-description.md").read_text(encoding="utf-8")
        self.assertIn(f"# Hold the Pull {version}\n", readme)
        notes = changelog.split("\n## v", 2)[1].split("\n- ", 1)[1].strip()
        notes = re.sub(r"^### (.+)$", r"**\1**", notes, flags=re.M)
        for guide in (readme, draft):
            intro = guide.split("\n## Break alerts\n", 1)[0]
            self.assertIn("Version 1.3.0 gives everyone a fresh start with clean defaults.", intro)
            self.assertIn("Hold the Pull clears all data saved by earlier versions", intro)
            published = guide.split("## What's new\n\n", 1)[1].split("\nSee the [changelog]", 1)[0].strip()
            self.assertEqual(published, f"Version {version} · {notes}")
        self.assertIn(f"tag=v{version}\n", (ROOT / "docs/curseforge.md").read_text(encoding="utf-8"))

    def test_break_instructions_match_in_both_guides(self):
        readme = (ROOT / "README.md").read_text(encoding="utf-8")
        draft = (ROOT / "docs/curseforge-description.md").read_text(encoding="utf-8")
        instructions = readme.split("## Break alerts\n")[1].split("<details>")[0]
        published = draft.split("## Break alerts\n")[1].split("## Get started")[0]
        published = re.sub(r"https://raw\.githubusercontent\.com/[^)]+/docs/images/", "docs/images/", published)
        self.assertIn("Hold the pull, eating/drinking.", instructions)
        self.assertIn("Done eating/drinking, ready.", instructions)
        self.assertIn("Break interrupted, back in the fight.", instructions)
        self.assertIn("Out of mana, need a drink.", instructions)
        self.assertEqual(instructions, published)

    def test_forever_player_summary_matches_the_store(self):
        heading = "### What Hold the Pull can and can't do in Forever\n"

        def summary(path):
            text = (ROOT / path).read_text(encoding="utf-8")
            return text.split(heading, 1)[1].split("\n##", 1)[0].strip()

        player_text = summary("README.md")
        self.assertTrue(player_text)
        self.assertEqual(player_text, summary("docs/curseforge-description.md"))

    def test_break_wording(self):
        for path in ("HoldThePull/Strings.lua", "README.md", "docs/curseforge-description.md"):
            text = (ROOT / path).read_text(encoding="utf-8")
            self.assertIn("when combat interrupts your break.", text)
        release = (ROOT / "CHANGELOG.md").read_text(encoding="utf-8").split("\n## v", 2)[1]
        self.assertIn("If you eat and drink together, Done waits until both have finished or you move away.", release)

    def test_readme_badges_follow_the_introduction(self):
        intro = (ROOT / "README.md").read_text(encoding="utf-8").split("\n## Install\n")[0]
        self.assertTrue(intro.endswith("\n</p>\n"))
        self.assertNotIn("[Latest release](", intro)
        badges = intro.partition('<p align="center">')[2]
        self.assertEqual(re.findall(r'<a href="([^"]+)"><img src="([^"]+)"', badges), [
            ("https://github.com/javiergusart/hold-the-pull/releases",
             "https://img.shields.io/github/v/release/javiergusart/hold-the-pull"),
            ("https://www.curseforge.com/wow/addons/hold-the-pull",
             "https://img.shields.io/curseforge/dt/1854105?label=CurseForge%20downloads&color=F16436"),
            ("https://ko-fi.com/jeglr",
             "https://img.shields.io/badge/Support%20me%20on-Ko--fi-FF5E5B?logo=ko-fi&logoColor=white"),
        ])

    def test_player_guides_show_the_same_three_images(self):
        for name in ("README.md", "docs/curseforge-description.md"):
            with self.subTest(document=name):
                text = (ROOT / name).read_text(encoding="utf-8")
                self.assertTrue(text.startswith("![Hold the Pull. Let healers drink."))
                images = re.findall(r"!\[[^\]]+\]\(([^)]+)\)", text)
                if name.startswith("docs/"):
                    prefix = r"^https://raw\.githubusercontent\.com/javiergusart/hold-the-pull/[0-9a-f]{40}/"
                    for url in images:
                        self.assertRegex(url, prefix)
                    images = [re.sub(prefix, "", url) for url in images]
                self.assertEqual(images, [
                    "docs/images/hold-the-pull-banner.png",
                    "docs/images/hold-the-pull-chat.png",
                    "docs/images/hold-the-pull-settings.png",
                ])

    @unittest.skipUnless((ROOT / ".git").exists(), "No local Git history")
    def test_pinned_artwork_matches_approved_hashes(self):
        approved = runpy.run_path(str(ROOT / "docs/art/check_assets.py"))["APPROVED"]
        text = (ROOT / "docs/curseforge-description.md").read_text(encoding="utf-8")
        pins = re.findall(r"/([0-9a-f]{40})/(docs/images/hold-the-pull-([\w-]+)\.png)\)", text)
        self.assertEqual(len(pins), 3)
        for commit, path, name in pins:
            with self.subTest(image=name, commit=commit):
                if subprocess.run(["git", "cat-file", "-e", commit], cwd=ROOT).returncode == 1:
                    self.skipTest("Pinned commit unavailable locally")
                blob = subprocess.check_output(["git", "cat-file", "blob", f"{commit}:{path}"], cwd=ROOT)
                self.assertEqual(sha256(blob).hexdigest(), approved[name])

    def test_art_scripts_with_legacy_pillow(self):
        Image.init()
        legacy = SimpleNamespace(open=Image.open, LANCZOS=getattr(Image, "Resampling", Image).LANCZOS)
        rendered = {}

        def capture(image, path):
            rendered[path] = image

        with patch("PIL.Image", legacy), patch.object(Image.Image, "save", capture):
            with self.subTest(script="check_assets.py"):
                runpy.run_path(str(ROOT / "docs/art/check_assets.py"), run_name="__main__")
            with self.subTest(script="render.py"):
                runpy.run_path(str(ROOT / "docs/art/render.py"), run_name="__main__")
                for name in ("icon.tga", "compartment-icon.tga"):
                    path = ROOT / "HoldThePull/Media" / name
                    with Image.open(path) as expected:
                        self.assertEqual(rendered[path].tobytes(), expected.tobytes())

    def test_local_inline_links_resolve_from_the_document(self):
        if (ROOT / ".git").exists():
            names = subprocess.check_output(["git", "ls-files", "-z", "--", "*.md"], cwd=ROOT)
            documents = (ROOT / name for name in names.decode().split("\0") if name)
        else:
            documents = ROOT.rglob("*.md")
        checked = 0
        for document in documents:
            for match in re.finditer(r"\]\(([^()\s]+)\)", document.read_text(encoding="utf-8")):
                url = urlsplit(match[1])
                if url.scheme or url.netloc or not url.path:
                    continue
                target = document.parent / unquote(url.path)
                with self.subTest(document=document.relative_to(ROOT), link=match[1]):
                    self.assertTrue(target.exists(), f"missing {target}")
                checked += 1
        self.assertGreater(checked, 0)


if __name__ == "__main__":
    unittest.main()
