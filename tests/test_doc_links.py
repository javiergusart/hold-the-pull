from pathlib import Path
import re
import subprocess
import unittest
from urllib.parse import unquote, urlsplit


ROOT = Path(__file__).resolve().parents[1]


class DocumentationLinks(unittest.TestCase):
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
