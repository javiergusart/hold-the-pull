from pathlib import Path
import re
import subprocess
import unittest
from urllib.parse import unquote, urlsplit


ROOT = Path(__file__).resolve().parents[1]


class DocumentationLinks(unittest.TestCase):
    def test_local_inline_links_resolve_from_the_document(self):
        paths = subprocess.check_output(
            ["git", "ls-files", "-z", "--", "*.md"], cwd=ROOT,
        ).decode().split("\0")
        checked = 0
        for name in filter(None, paths):
            document = ROOT / name
            for match in re.finditer(r"\]\(([^()\s]+)\)", document.read_text(encoding="utf-8")):
                url = urlsplit(match[1])
                if url.scheme or url.netloc or not url.path:
                    continue
                target = document.parent / unquote(url.path)
                with self.subTest(document=name, link=match[1]):
                    self.assertTrue(target.exists(), f"missing {target}")
                checked += 1
        self.assertGreater(checked, 0)


if __name__ == "__main__":
    unittest.main()
