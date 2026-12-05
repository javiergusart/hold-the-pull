import sys
from pathlib import Path
from tempfile import TemporaryDirectory
import unittest
from unittest.mock import patch

from PIL import Image, ImageDraw, ImageFont

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "docs" / "art"))
import render


class BannerCopyTest(unittest.TestCase):
    def test_banner_draws_the_approved_tagline(self):
        drawn = []
        draw_text = ImageDraw.ImageDraw.text

        def record_text(draw, xy, text, *args, **kwargs):
            drawn.append(text)
            return draw_text(draw, xy, text, *args, **kwargs)

        tile = Image.new("RGBA", (16, 16), "navy")
        with TemporaryDirectory() as directory, \
                patch.object(render, "IMAGES", Path(directory)), \
                patch.object(render, "face", return_value=ImageFont.load_default()), \
                patch.object(ImageDraw.ImageDraw, "text", record_text):
            render.export_banner(tile, tile, None)
        self.assertIn("Let healers drink.", drawn)


if __name__ == "__main__":
    unittest.main()
