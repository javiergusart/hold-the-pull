"""Export the Hold the Pull flask and listing art."""

import argparse
from functools import partial
from hashlib import sha256
from io import BytesIO
from pathlib import Path
import random
import subprocess
from tempfile import TemporaryDirectory
import xml.etree.ElementTree as ET

from PIL import Image, ImageChops, ImageColor, ImageDraw, ImageFilter, ImageFont, ImageOps


ART = Path(__file__).resolve().parent
ROOT = ART.parents[1]
IMAGES = ROOT / "docs/images"
SOURCE = ART / "src"
LANCZOS = Image.Resampling.LANCZOS
SVG = SOURCE / "hold-the-pull-icon.svg"
SPRITE_SIZES = (16, 20, 23, 32)
FONT_REVISION = "6ebe737e44fd64ee736bbc6feed6136a6dbfd222"
FONT_INPUTS = (
    ("--cinzel", "Cinzel", "f4d83d34d1f6c741193e4acf4b3dff9531e5a67b6aa65228d00a7db72a4e0f34"),
    ("--archivo", "Archivo Narrow", "adbe027f625c8393ae0f6e174e32e233dda485bc3eda5153ce428275394ef97f"),
    ("--eczar", "Eczar", "b52af3a3b457f9b2278612b73c97eaf28270ffc91c99e4c90471cc15bb8748c6"),
)


def raster_flask(ground, *, banner_light=False, icon_ground=False):
    ET.register_namespace("", "http://www.w3.org/2000/svg")
    document = ET.parse(SVG).getroot()
    unwanted = "flask" if ground else "setting"
    document.remove(next(group for group in document if group.get("id") == unwanted))
    if banner_light or icon_ground:
        elements = {element.get("id"): element for element in document.iter() if element.get("id")}
        if banner_light:
            elements["banner-rim"].attrib.pop("display")
        if icon_ground:
            elements["icon-vignette"].attrib.pop("display")
    with TemporaryDirectory(prefix="htp-svg-") as temporary:
        source = Path(temporary) / "flask.svg"
        ET.ElementTree(document).write(source)
        # The SVG decoder returns premultiplied pixels. Pillow composites straight alpha.
        raster = subprocess.run(
            ["ffmpeg", "-hide_banner", "-loglevel", "error", "-i", str(source),
             "-vf", "format=gbrap,unpremultiply=inplace=1",
             "-frames:v", "1", "-f", "image2pipe", "-c:v", "png", "pipe:1"],
            stdout=subprocess.PIPE, check=True,
        )
    return Image.open(BytesIO(raster.stdout)).convert("RGBA")


def brush_field(image, rng, zone, colors, count, length, slope, strength):
    layer = Image.new("RGBA", image.size)
    draw = ImageDraw.Draw(layer)
    x0, y0, x1, y1 = zone
    feather = min(23, (x1 - x0) / 4, (y1 - y0) / 4)
    pigments = [ImageColor.getrgb(color) for color in colors]
    for _ in range(count):
        x = rng.randrange(x0, x1)
        y = rng.randrange(y0, y1)
        reach = rng.uniform(*length)
        run = reach if abs(slope) < 1 else reach / abs(slope)
        rise = run * rng.uniform(slope - .26, slope + .26)
        width = rng.uniform(.7, min(reach / 2 + .3, 5))
        edge = min(x - x0, x1 - x, y - y0, y1 - y)
        pressure = rng.uniform(.12, 1) * strength * min(1, edge / feather)
        pigment = rng.choice(pigments)
        draw.polygon([(x, y), (x + .24 * run, y + .3 * rise - width),
                      (x + .73 * run, y + .8 * rise - width * .5),
                      (x + run, y + rise), (x + .47 * run, y + .42 * rise + width * .46)],
                     fill=(*pigment, int(pressure)))
    return layer


def finish_flask(*, banner_light=False):
    underpaint = raster_flask(False, banner_light=banner_light)
    alpha = underpaint.getchannel("A")
    blurred = underpaint.filter(ImageFilter.GaussianBlur(1.9))
    brushed = Image.blend(underpaint, blurred, .30)
    rng = random.Random(286)
    fields = (
        ((94, 215, 236, 308), ("#94b6b2", "#284661", "#80a3a7"), 1160, (3, 19), -.47, 41),
        ((224, 145, 313, 215), ("#82a5a1", "#32445c", "#566f82"), 560, (2, 12), -2.4, 41),
        ((270, 212, 400, 290), ("#555b79", "#20283e", "#656c82"), 850, (2, 16), .58, 32),
        ((84, 298, 187, 395), ("#a7d4dd", "#2a789b", "#71a9c7"), 1150, (2, 15), -.46, 33),
        ((192, 387, 353, 470), ("#1c3657", "#58728d", "#102743"), 960, (3, 22), .25, 32),
        ((325, 304, 447, 436), ("#546589", "#242c53", "#557993"), 1100, (2, 13), -.72, 31),
        ((238, 27, 302, 93), ("#e6bc83", "#644044", "#b47b57"), 670, (1.4, 8), -3.8, 70),
        ((214, 95, 311, 140), ("#f9d89d", "#906042", "#e6b472"), 470, (1, 9), -.14, 69),
    )
    for zone in fields:
        marks = brush_field(underpaint, rng, *zone)
        marks.putalpha(ImageChops.multiply(marks.getchannel("A"), alpha))
        brushed.alpha_composite(marks)

    brushed.putalpha(alpha)
    return brushed


def finish_ground(*, icon=False):
    ground = raster_flask(True, icon_ground=icon)
    rng = random.Random(167)
    fields = (
        ((0, 9, 505, 482), ("#292c40", "#1c2c41", "#10182a"), 3500, (4, 92), -.28, 44),
        ((0, 145, 502, 512), ("#333244", "#1d293f", "#0f1527"), 5700, (1.5, 24), -.29, 45),
        ((0, 116, 301, 346), ("#3d3949", "#373749", "#222133"), 1700, (4, 54), -.30, 36),
    )
    for zone in fields:
        ground.alpha_composite(brush_field(ground, rng, *zone).filter(ImageFilter.GaussianBlur(.54)))
    return ground


def icon_tile(flask, ground):
    # Keep the stopper and foot inside the bundled minimap wrapper's inset crop.
    ground = ground.copy()
    ground.alpha_composite(flask.resize((554, 496), LANCZOS), (-21, 8))
    return ground.convert("RGB")


def export_icons(flask, ground):
    tile = icon_tile(flask, ground)
    tile.convert("RGBA").save(IMAGES / "hold-the-pull-icon-512.png", optimize=True)
    tile.resize((64, 64), LANCZOS).save(IMAGES / "hold-the-pull-icon-64.png", optimize=True)
    tile.resize((64, 64), LANCZOS).convert("RGBA").save(ROOT / "HoldThePull/Media/icon.tga")


def decode_sprite(source, size):
    palette = {
        " ": "#00000000", ".": "#00000000", "x": "#242b42", "d": "#384e68", "s": "#364365", "D": "#0a1424",
        "b": "#285e88", "a": "#4c9ccc", "l": "#84bacd", "h": "#bce0e6", "H": "#c9eefb",
        "v": "#2a4a6ab8", "w": "#6cc4ee", "W": "#8ad3f3", "I": "#f4fbff", "J": "#fff1ca",
        "k": "#745047", "c": "#b68658", "t": "#dfb982", "T": "#f0d9a6", "q": "#966449", "e": "#6b4526",
        "m": "#ab7843", "g": "#d6ab60", "G": "#f4d998", "r": "#577887",
        "o": "#3a2414", "P": "#edc36a", "n": "#172f53",
    }
    picture = Image.new("RGBA", (size, size))
    rows = source.read_text().splitlines()
    if len(rows) != size:
        raise ValueError(f"{source.name} has {len(rows)} rows, expected {size}")
    for y, row in enumerate(rows):
        if len(row) > size:
            raise ValueError(f"{source.name} row {y + 1} is {len(row)} columns wide, expected at most {size}")
        for x, symbol in enumerate(row):
            color = palette.get(symbol)
            if color is None:
                raise ValueError(f"{source.name} row {y + 1} column {x + 1} has unknown symbol {symbol!r}")
            picture.putpixel((x, y), ImageColor.getcolor(color, "RGBA"))
    return picture


def export_sprites(libresprite):
    targets = ART / "pixels"
    targets.mkdir(exist_ok=True)
    for size in SPRITE_SIZES:
        picture = decode_sprite(SOURCE / f"flask-{size}.pixels", size)
        with TemporaryDirectory(prefix="htp-pixels-") as temporary:
            source = Path(temporary) / "flask.png"
            picture.save(source)
            subprocess.run([libresprite, "--batch", str(source), "--save-as", str(targets / f"flask-{size}.png")],
                           check=True)
        if size == 16:
            picture.save(ROOT / "HoldThePull/Media/compartment-icon.tga")


def read_font(expected_sha256, path):
    try:
        data = Path(path).read_bytes()
    except OSError as error:
        raise argparse.ArgumentTypeError(str(error)) from error
    if sha256(data).hexdigest() != expected_sha256:
        raise argparse.ArgumentTypeError(f"{path} does not match the variable TTF from google/fonts at {FONT_REVISION}")
    return data


def face(data, size, weight):
    font = ImageFont.truetype(BytesIO(data), size)
    font.set_variation_by_axes([weight])
    return font


def wordmark_line(words, font, tracking):
    width = int(font.getlength(words) + len(words) * tracking) + 12
    mask = Image.new("L", (width, font.size * 2))
    draw = ImageDraw.Draw(mask)
    for index, glyph in enumerate(words):
        offset = font.getlength(words[:index + 1]) - font.getlength(glyph)
        draw.text((5 + index * tracking + offset, 4), glyph, fill=255, font=font, anchor="lt")
    return mask.crop(mask.getbbox())


def gold_type(canvas, mask, x, y):
    pigment = Image.new("RGBA", mask.size)
    draw = ImageDraw.Draw(pigment)
    for row in range(pigment.height):
        value = row / pigment.height
        draw.line((0, row, pigment.width, row), (int(242 - 33 * value), int(211 - 57 * value), int(151 - 63 * value)))
    wear = brush_field(pigment, random.Random(541), (0, 0, pigment.width, pigment.height),
                       ("#a8784c", "#fff0c7", "#c79156"), 1900, (1.3, 8), -.20, 53)
    pigment.alpha_composite(wear)
    pigment.putalpha(mask)
    shadow = Image.new("RGBA", mask.size, "#130f17")
    shadow.putalpha(mask.point(lambda coverage: coverage * .68))
    canvas.alpha_composite(shadow, (x + 1, y + 2))
    canvas.alpha_composite(pigment, (x, y))


def export_banner(flask, ground, cinzel):
    banner = ImageOps.fit(ground, (1600, 500), LANCZOS, centering=(.5, .42))
    banner = Image.alpha_composite(banner, Image.new("RGBA", banner.size, "#090f1d80"))
    subject = flask.crop(flask.getchannel("A").getbbox())
    subject = subject.resize((round(subject.width * 350 / subject.height), 350), LANCZOS)
    center_x, top = 1157, 72
    left = center_x - subject.width // 2
    foot = top + subject.height
    shadow = Image.new("RGBA", banner.size)
    shadow_draw = ImageDraw.Draw(shadow)
    shadow_draw.ellipse((left + 18, foot - 10, left + subject.width + 41, foot + 18), fill="#050b16b0")
    banner.alpha_composite(shadow.filter(ImageFilter.GaussianBlur(13)))
    banner.alpha_composite(subject, (left, top))

    gold_type(banner, wordmark_line("HOLD THE", face(cinzel, 69, 670), 11), 168, 69)
    gold_type(banner, wordmark_line("PULL", face(cinzel, 273, 710), 16), 165, 136)
    draw = ImageDraw.Draw(banner)
    draw.text((168, 373), "Let healers drink.", fill="#e4d8c3", font=face(cinzel, 38, 440), anchor="lt")
    banner.save(IMAGES / "hold-the-pull-banner.png", optimize=True)


def export_preview(ground, archivo, eczar):
    preview = ImageOps.fit(ground, (1200, 320), LANCZOS)
    preview.alpha_composite(Image.new("RGBA", preview.size, "#101521a0"))
    draw = ImageDraw.Draw(preview)
    draw.rectangle((32, 22, 1167, 297), outline="#3a4a63")

    warning = "Hold the pull. Elowen is eating/drinking."
    title_face = face(eczar, 48, 550)
    draw.text((601, 71), warning, fill="#000000", font=title_face, anchor="mt")
    draw.text((600, 70), warning, fill="#edaa75", font=title_face, anchor="mt")

    draw.rectangle((145, 192, 1055, 278), fill="#0e1421", outline="#555059")
    draw.line((146, 194, 1054, 194), fill="#24283b")
    draw.polygon([(146, 192), (153, 161), (160, 155), (253, 155), (261, 162), (267, 192)],
                 fill="#171d2a", outline="#766557")
    text_face = face(archivo, 26, 620)
    draw.text((207, 166), "General", fill="#000000", font=text_face, anchor="mt")
    draw.text((206, 165), "General", fill="#ffd100", font=text_face, anchor="mt")
    chat_face = face(archivo, 32, 520)
    line = "[Party] [Elowen]: Hold the pull, eating/drinking (food/mana break)."
    draw.text((168, 223), line, fill="#000000", font=chat_face, anchor="lt")
    draw.text((167, 222), line, fill="#c9c9ec", font=chat_face, anchor="lt")
    preview.convert("RGB").save(IMAGES / "hold-the-pull-preview.png", optimize=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--libresprite", default="libresprite", help="Path to LibreSprite")
    for flag, family, digest in FONT_INPUTS:
        parser.add_argument(flag, required=True, type=partial(read_font, digest), help=f"{family} variable TTF")
    args = parser.parse_args()
    flask, ground = finish_flask(), finish_ground()
    icon_ground = finish_ground(icon=True)
    export_icons(flask, icon_ground)
    export_sprites(args.libresprite)
    export_banner(finish_flask(banner_light=True), ground, args.cinzel)
    export_preview(ground, args.archivo, args.eczar)


if __name__ == "__main__":
    main()
