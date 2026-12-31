"""Convert the approved 64px icon to the two in-game TGA textures."""

from pathlib import Path

from PIL import Image


ROOT = Path(__file__).resolve().parents[2]
MEDIA = ROOT / "HoldThePull/Media"


if __name__ == "__main__":
    with Image.open(ROOT / "docs/images/hold-the-pull-icon-64.png") as source:
        icon = source.convert("RGBA")
    icon.save(MEDIA / "icon.tga")
    icon.resize((16, 16), getattr(Image, "Resampling", Image).LANCZOS).save(MEDIA / "compartment-icon.tga")
