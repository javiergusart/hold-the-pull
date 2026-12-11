# Publishing a release

Run `scripts/check.sh` from the checkout, then tag the reviewed commit and push the tag. The release workflow verifies the package and publishes release notes for a stable version tag. [Release workflow](../.github/workflows/release.yml)

Build and verify the tagged ZIP from a Git checkout that has the release tag. You need Bash 4.3 or newer, Git, curl, zip, unzip, and Python 3.9 or newer with PyYAML. Set `tag` to the release you are publishing.

```sh
tag=v1.2.0
release_dir=$(mktemp -d)
python3 scripts/package-preflight.py "$tag" "$release_dir/HoldThePull-$tag-forever.zip"
```

The preflight checks that both release jobs pin the same BigWigs Packager revision in the tagged workflow. It builds with uploads disabled and verifies the ZIP against the tagged source.

Attach the verified ZIP to the GitHub release for manual installs. For a manual CurseForge upload, select the same file in the Author Dashboard, choose the Forever version matching the TOC Interface, and select **Release**. [CurseForge file upload guide](https://support.curseforge.com/support/solutions/articles/9000197242-file-types-and-additional-fields)

For workflow publishing, create the `curseforge-release` environment with a tag-only deployment policy and add its `CF_API_KEY` secret. Set the repository Actions variables `CURSEFORGE_PROJECT_ID` to the numeric project ID and `CURSEFORGE_PUBLISH_ENABLED` to `true`. Dispatch the workflow on the stable tag with `publish_to_curseforge` selected.

Use the player-facing Markdown for the CurseForge project description. The release workflow reads the file changelog from `CHANGELOG.md`. [CurseForge description](curseforge-description.md)
