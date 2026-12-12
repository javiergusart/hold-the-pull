# Artwork sources and licenses

The [banner](../images/hold-the-pull-banner.png), [chat example](../images/hold-the-pull-chat.png) and [settings](../images/hold-the-pull-settings.png) are the finished images for the README and CurseForge. Use the [512 px icon](../images/hold-the-pull-icon-512.png) for the project logo.

## In-game icons

To [rebuild both textures](render.py) from the [64 px icon](../images/hold-the-pull-icon-64.png), install Pillow and run these commands from the repository root.

```sh
python3 docs/art/render.py
python3 docs/art/check_assets.py
```

The addon and minimap use [icon.tga](../../HoldThePull/Media/icon.tga). The addon compartment uses [compartment-icon.tga](../../HoldThePull/Media/compartment-icon.tga).

Update the expected hashes in [check_assets.py](check_assets.py) only when new art is approved. Pin the CurseForge image links to the commit that contains the new files.

## Licenses

The original artwork, including the [listing images](../images) and [addon textures](../../HoldThePull/Media/), is covered by the [All Rights Reserved](../../LICENSE) notice.

The chat and settings images use [Eczar](https://github.com/google/fonts/blob/6ebe737e44fd64ee736bbc6feed6136a6dbfd222/ofl/eczar/OFL.txt) and [Source Sans 3](https://github.com/google/fonts/blob/6ebe737e44fd64ee736bbc6feed6136a6dbfd222/ofl/sourcesans3/OFL.txt). Both use the SIL Open Font License 1.1.
