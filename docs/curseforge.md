# Publishing a release

To preview the 1.3.0 release notes before tagging, run `scripts/changelog-section.sh v1.3.0 CHANGELOG.md`.

Run `scripts/check.sh` before tagging the approved commit. Pushing a stable version tag runs the workflow. It verifies the ZIP and creates the GitHub release with that version’s changelog entry. It doesn’t attach the ZIP. [Release workflow](../.github/workflows/release.yml)

To build and verify the install ZIP locally, set `tag` to the release tag in your checkout. The command requires Bash 4.3+, Git, curl, zip, unzip and Python 3.9+ with PyYAML.
<!-- Match the example tag to the TOC version. -->
```sh
tag=v1.3.0
release_dir=$(mktemp -d)
python3 scripts/package-preflight.py "$tag" "$release_dir/HoldThePull-$tag-forever.zip"
```

After the workflow creates the GitHub release, open it, choose **Edit** and attach that verified ZIP by hand. Players download it from there for a manual install. For a manual CurseForge upload, use the same ZIP, select **Release**, and choose the Forever version matching the TOC. [File upload guide](https://support.curseforge.com/support/solutions/articles/9000197242-file-types-and-additional-fields)

For automated uploads, restrict the `curseforge-release` environment to tags and store `CF_API_KEY` there. Set the Actions variables `CURSEFORGE_PROJECT_ID` to the numeric project ID and `CURSEFORGE_PUBLISH_ENABLED` to `true`. Run the workflow on the tag with `publish_to_curseforge` selected.

Use the [project summary](curseforge-summary.md) and [project description](curseforge-description.md) for the store page. Set the [512 px icon](images/hold-the-pull-icon-512.png) as the project logo. Add the [banner](images/hold-the-pull-banner.png), [chat example](images/hold-the-pull-chat.png) and [settings](images/hold-the-pull-settings.png) to the gallery in that order.
