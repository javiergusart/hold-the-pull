# Artwork sources and licenses

The [banner](../images/hold-the-pull-banner.png), [chat example](../images/hold-the-pull-chat.png) and [settings](../images/hold-the-pull-settings.png) are the finished images for the README and CurseForge. Use the [512 px icon](../images/hold-the-pull-icon-512.png) for the project logo.

## In-game icons

The [64 px icon](../images/hold-the-pull-icon-64.png) supplies both game textures. With Pillow installed, run these commands from the repository root.

```sh
python3 docs/art/render.py
python3 docs/art/check_assets.py
```

The [converter](render.py) writes only [icon.tga](../../HoldThePull/Media/icon.tga) at 64 × 64 for the addon and minimap, and [compartment-icon.tga](../../HoldThePull/Media/compartment-icon.tga) at 16 × 16 for the addon compartment. Both use uncompressed 32-bit RGBA.

The [asset check](check_assets.py) compares the PNG dimensions and SHA-256 hashes with the approved files, then checks both textures against the small icon. Update the expected hashes only when new art is approved. Pin the CurseForge image links to the commit that contains the new files.

## Licenses

The original artwork, including the [listing images](../images) and [addon textures](../../HoldThePull/Media/), is covered by the [All Rights Reserved](../../LICENSE) notice.

The chat and settings images use [Eczar](https://github.com/google/fonts/blob/6ebe737e44fd64ee736bbc6feed6136a6dbfd222/ofl/eczar/OFL.txt) and [Source Sans 3](https://github.com/google/fonts/blob/6ebe737e44fd64ee736bbc6feed6136a6dbfd222/ofl/sourcesans3/OFL.txt). Both use the SIL Open Font License 1.1.
