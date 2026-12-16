"""Check the approved PNGs and the in-game textures made from the small icon."""

from hashlib import sha256
from pathlib import Path

from PIL import Image


ROOT = Path(__file__).resolve().parents[2]
IMAGES = ROOT / "docs/images"
APPROVED = {
    "banner": ((1600, 500), "f524d3778c828c367e77a0e7eb70b7da6ed3d9397262e2cab5044fdfc213609b"),
    "chat": ((1600, 844), "59f1155b0cf018fd1fe7aa48f5cf3f01a5177b58ee82a9d360e1969ce530d536"),
    "settings": ((1600, 1351), "0c82b799d819b0987b0ce14992e905c0d12e9c32e884827ea41202be3bfa49bd"),
    "icon-512": ((512, 512), "153f8dd4292af472cc78e756712265d7d02248295ae41edaf69f4341e339c5d6"),
    "icon-64": ((64, 64), "def412f67496e1743c3098406c064083b9211cf8778f3c23575424375d81a277"),
}


def check_pngs():
    for name, (size, digest) in APPROVED.items():
        path = IMAGES / f"hold-the-pull-{name}.png"
        with Image.open(path, formats=["PNG"]) as image:
            if image.size != size:
                raise ValueError(f"{path.name} has size {image.size}, expected {size}")
        if sha256(path.read_bytes()).hexdigest() != digest:
            raise ValueError(f"{path.name} differs from the approved artwork")


def check_texture(name, expected):
    path = ROOT / "HoldThePull/Media" / name
    with path.open("rb") as file:
        header = file.read(18)
        if header[:3] != bytes([0, 0, 2]) or header[16:] != bytes([32, 8]):
            raise ValueError(f"{name} must be an uncompressed bottom-up 32-bit TGA with 8-bit alpha")
        with Image.open(file, formats=["TGA"]) as texture:
            if texture.size != expected.size or texture.mode != "RGBA":
                raise ValueError(f"{name} must be an RGBA image of size {expected.size}")
            if texture.tobytes() != expected.tobytes():
                raise ValueError(f"{name} differs from the approved icon")


if __name__ == "__main__":
    try:
        check_pngs()
        with Image.open(IMAGES / "hold-the-pull-icon-64.png") as source:
            icon = source.convert("RGBA")
        check_texture("icon.tga", icon)
        check_texture("compartment-icon.tga", icon.resize((16, 16), Image.Resampling.LANCZOS))
    except (OSError, ValueError) as error:
        raise SystemExit(str(error)) from None
    print(f"Verified {len(APPROVED)} PNG sizes and hashes, 2 TGA formats and dimensions, and 2 TGA pixel matches.")
