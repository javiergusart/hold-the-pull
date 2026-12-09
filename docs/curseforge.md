# Publishing a release

Track the checklist in the release pull request (PR) and link each PR included in the release.

## 1. Plan the change

- [ ] **Owner and maintainer.** Describe the problem with an in-game example. Agree on what the player should see after the change.
- [ ] **Maintainer and WoW Forever specialist.** Before implementing core behavior, compare the most-downloaded addon that does the same job. Record its link, download count and relevant behavior, or note that no direct match exists. Have the specialist confirm any Forever client behavior the change relies on.

## 2. Build and discuss the change

- [ ] **Maintainer.** Open one draft PR per change after the first working commit. Use the project's `jeglr` GitHub noreply identity for release commits. Write a plain title and description covering the problem, the change and how it was tested. Keep both current as the PR changes.
- [ ] **Owner and maintainer.** Compare the result with the in-game example and revise as needed. The owner tests in game on their own schedule. When the owner reports readiness, record the build they tested.

## 3. Check efficiency and correctness

- [ ] **Maintainer.** Measure the same workload before and after optimization. Treat a 100× speedup and a 50% reduction in code as stretch goals. Keep changes that preserve player behavior and report the measured results.
- [ ] **Maintainer.** Cover each fixed bug with a repeatable property test across varied inputs or event orders. For each rule that must always hold, show what the checks prove and within what limits, or give a counterexample. For example, only a group that received Hold should receive its matching Done.

## 4. Prepare the release for review

- [ ] **Maintainer.** Compare the last public release tag with the combined changes that will ship. Write the changelog and the shorter in-game What's New from that diff. In both, use **New**, **Improved** and **Fixed**, with **Extras** in its own final section. Use the same version's changelog on GitHub and CurseForge.
- [ ] **Maintainer.** Update the README, affected guides and CurseForge description for changed commands, defaults, images and links. Match the addon version to the planned tag. Update `Interface` in `HoldThePull_Camelot.toc` when the WoW Forever specialist confirms a client interface change. Run `scripts/check.sh` and verify the combined build's ZIP locally. [WoW game versions and flavors](https://support.curseforge.com/support/solutions/articles/9000209856)
- [ ] **Independent reviewer.** Review the final changes in each PR and run the relevant checks. Compare both sets of notes with the full release diff for omissions and unsupported claims. The maintainer fixes each finding. The reviewer checks the fixes before marking the change ready.
- [ ] **Owner approves merge.** Wait for explicit approval of the named PRs, then squash-merge them. Check the author and contents of the resulting commit on `main`. Have the reviewer recheck any differences and record the exact commit to release.

## 5. Release day

- [ ] **Owner approves release.** The owner's in-game readiness must cover the behavior being shipped. If that behavior changed after testing, wait for the owner's updated report. After separate, explicit release approval, tag the recorded commit as `vX.Y.Z` and push the tag. This publishes the GitHub release notes. Build and verify the install ZIP from that tag and attach it to the GitHub release. [Release workflow](../.github/workflows/release.yml)
- [ ] **Maintainer · Files.** Upload the verified ZIP in the CurseForge Author Dashboard or run the enabled publish workflow on the same tag. Check the display name, release type (**Release** for stable updates, **Alpha** or **Beta** for previews), Forever game version, changelog, publication time and any additional files. Set these fields before a manual upload or verify them after an automated upload. Check Files before retrying an upload with an uncertain result. [File fields](https://support.curseforge.com/support/solutions/articles/9000197242-file-types-and-additional-fields)
- [ ] **Maintainer · Description.** Update the summary, description, installation steps and embedded media. Check the name, logo, public visibility, WoW Addons class, Chat & Communication and Healer categories, **All Rights Reserved** license and **jeglr** credit. Check the source, issue tracker, donation button and any wiki or social links. [Project settings](https://support.curseforge.com/support/solutions/articles/9000199552-project-submission-guide-and-tips) · [Donation destination](https://ko-fi.com/jeglr)
- [ ] **Maintainer · Gallery.** Refresh affected screenshots, videos, titles, captions and display order. Label illustrations and give new public media descriptive filenames, such as `hold-the-pull-wow-forever-fortitude-party-frames.png`. [Gallery controls](https://blog.curseforge.com/curseforge-platform-release-notes-february/)
- [ ] **Maintainer · Relations.** Compare project defaults and file relations with the contents of the ZIP. Mark bundled libraries such as LibDBIcon as embedded. Check required, optional and incompatible addons where applicable. [Project relations](https://www.curseforge.com/wow/addons/hold-the-pull/relations/dependencies)
- [ ] **Maintainer · Comments and settings.** Check release-related reports, comment settings and any pinned comment. Review member permissions, third-party distribution and translations if the release affects them. [Comment controls](https://blog.curseforge.com/platform-release-notes-mar/) · [Distribution setting](https://support.curseforge.com/support/solutions/articles/9000207877)
- [ ] **Maintainer · Public download.** Wait for moderation and address any rejection. If the approved file is held for manual publication, publish it when due. Download the default ZIP from CurseForge and verify it against the tag. Close the checklist when both sites' notes and downloads are live and the release PR links to both. [Public listing](https://www.curseforge.com/wow/addons/hold-the-pull)

## Packaging and publishing

The release workflow uses BigWigs Packager. The project's `.pkgmeta` sets the ZIP layout, exclusions and changelog. PR checks run locally. GitHub Actions uses a free standard runner for release tags and manual runs. BigWigs and WeakAuras also package version tags this way. [Packaging rules](../.pkgmeta) · [BigWigs workflow](https://github.com/BigWigsMods/BigWigs/blob/master/.github/workflows/build.yml) · [WeakAuras workflow](https://github.com/WeakAuras/WeakAuras2/blob/main/.github/workflows/build.yml)

Hold the Pull publishes to CurseForge. The packager also supports Wago and WoWInterface with the corresponding project ID and token. Wago accepts Forever files. Automated Forever uploads to WoWInterface require a newer packager than the pinned v2.7.0. [Packager guide](https://github.com/BigWigsMods/packager/blob/v2.7.0/README.md) · [WoWInterface support](https://github.com/BigWigsMods/packager/pull/206)

Build and verify the tagged ZIP from the main checkout of a Git clone with Bash 4.3 or newer, Git, curl, zip, unzip, and Python 3. Replace `v1.0.0` with your tag.

```sh
tag=v1.0.0
git switch --detach "$tag"
release_dir=$(mktemp -d)
curl -fsSL -o "$release_dir/release.sh" https://raw.githubusercontent.com/BigWigsMods/packager/01e8631a69c69d7654c788d152630d5fed9e3812/release.sh
GITHUB_REF="refs/tags/$tag" GITHUB_REF_NAME="$tag" bash "$release_dir/release.sh" -d -g forever -r "$release_dir"
python3 scripts/package-preflight.py "$(git rev-parse HEAD)" "${release_dir}/HoldThePull-${tag}-forever.zip" --verify-version="$tag"
```

Upload the verified ZIP from the CurseForge Author Dashboard. Select the current Forever game version that matches the TOC Interface value and choose file type **Release**. [CurseForge file upload guide](https://support.curseforge.com/support/solutions/articles/9000197242-file-types-and-additional-fields)

To publish from the workflow, create the `curseforge-release` environment in GitHub settings with a tag-only deployment policy. Set the repository Actions variables `CURSEFORGE_PROJECT_ID` to the numeric project ID and `CURSEFORGE_PUBLISH_ENABLED` to `true`. Add the `CF_API_KEY` secret in the `curseforge-release` environment. The job checks `CURSEFORGE_PUBLISH_ENABLED` before entering the environment, so set it at the repository level. Publishing stays off until `CURSEFORGE_PUBLISH_ENABLED` is `true`. Dispatch the workflow on the stable tag with `publish_to_curseforge` selected.
