"""Check the committed addon textures and sprite grids against their PNG exports.

Every required grid needs a matching PNG even if the renderer omits its size.
"""

from PIL import Image

from render import ART, IMAGES, ROOT, SOURCE, decode_sprite


REQUIRED_GRID_SIZES = (16, 20, 23, 32)


def check_png(picture, source, png_path, mode):
    with Image.open(png_path, formats=["PNG"]) as png:
        if png.size != picture.size:
            raise ValueError(
                f"{png_path.relative_to(ROOT)} has size {png.size}, expected {picture.size}"
            )
        if png.convert(mode).tobytes() != picture.convert(mode).tobytes():
            raise ValueError(
                f"{png_path.relative_to(ROOT)} differs from {source.relative_to(ROOT)} in {mode} pixels"
            )


def check_texture(texture, png_path, size, mode):
    label = texture.relative_to(ROOT)
    with texture.open("rb") as file:
        header = file.read(18)
        # TGA image type 2 is uncompressed true color.
        if len(header) != 18 or header[1] != 0 or header[2] != 2 or header[16] != 32:
            raise ValueError(f"{label} must be an uncompressed 32-bit true-color TGA")
        with Image.open(file, formats=["TGA"]) as picture:
            if picture.size != (size, size):
                raise ValueError(f"{label} has size {picture.size}, expected {(size, size)}")
            check_png(picture, texture, png_path, mode)


def main():
    try:
        check_texture(ROOT / "HoldThePull/Media/icon.tga", IMAGES / "hold-the-pull-icon-64.png", 64, "RGBA")
        check_texture(ROOT / "HoldThePull/Media/compartment-icon.tga", ART / "pixels/flask-16.png", 16, "RGBA")
        for size in REQUIRED_GRID_SIZES:
            grid = SOURCE / f"flask-{size}.pixels"
            png = ART / "pixels" / f"flask-{size}.png"
            check_png(decode_sprite(grid, size), grid, png, "RGBA")
    except (OSError, ValueError) as error:
        raise SystemExit(str(error)) from None
    print(f"Verified 2 TGA formats and dimensions, 2 TGA/PNG pairs, and {len(REQUIRED_GRID_SIZES)} grid/PNG pairs.")


if __name__ == "__main__":
    main()
