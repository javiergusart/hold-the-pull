from collections import Counter
import os
from pathlib import Path
import random
import re
import shlex
import shutil
import subprocess
import sys
import tempfile
import unittest
import zipfile

import yaml


SCRIPTS = Path(__file__).resolve().parents[1] / "scripts"
PREFLIGHT = SCRIPTS / "package-preflight.py"
PIN = "a1" * 20
OTHER_PIN = "b2" * 20
PACKAGER = "BigWigsMods/packager"


def workflow(package_pin, publish_pin):
    return f"""\
on: workflow_dispatch
jobs:
  package:
    runs-on: ubuntu-latest
    steps:
      - run: |
          echo 'uses: {PACKAGER}@main'
      - {{"uses": "{PACKAGER}@{package_pin}"}}
  publish-curseforge:
    runs-on: ubuntu-latest
    steps:
      - 'uses': >-
          {PACKAGER}@{publish_pin}
"""


class PackagePreflightTest(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        self.repo = self.root / "repo"
        self.archive = self.root / "package.zip"
        subprocess.run(["git", "init", "-q", "--template=", self.repo], check=True)
        self.workflow = self.repo / ".github/workflows/release.yml"
        self.workflow.parent.mkdir(parents=True)
        addon = self.repo / "HoldThePull"
        addon.mkdir()
        (addon / "HoldThePull_Camelot.toc").touch()
        curl = self.root / "curl"
        curl.write_text('#!/bin/sh\nprintf "%s\\n" "$@"\nexit 22\n')
        curl.chmod(0o755)

    def commit_workflow(self, content):
        self.workflow.write_text(content)
        return self.commit_fixture()

    def commit_fixture(self):
        subprocess.run(["git", "add", "."], cwd=self.repo, check=True)
        subprocess.run(
            ["git", "-c", "user.name=Test", "-c", "user.email=test@example.org",
             "-c", "commit.gpgSign=false", "commit", "-qm", "Fixture"],
            cwd=self.repo, check=True,
            env={**os.environ, "GIT_AUTHOR_DATE": "2000-01-01T00:00:00Z",
                 "GIT_COMMITTER_DATE": "2000-01-01T00:00:00Z"},
        )
        return subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=self.repo, text=True).strip()

    def preflight(self, commit, *args):
        return subprocess.run(
            [sys.executable, PREFLIGHT, commit, self.archive, *args],
            cwd=self.repo,
            env={**os.environ, "PATH": str(self.root) + os.pathsep + os.environ["PATH"]},
            capture_output=True,
            text=True,
        )

    def test_download_uses_the_selected_workflow(self):
        older = self.commit_workflow(workflow(PIN, PIN))
        newer = self.commit_workflow(workflow(OTHER_PIN, OTHER_PIN))
        self.workflow.write_text(workflow("main", "main"))
        for commit, pin in ((older, PIN), (newer, OTHER_PIN)):
            with self.subTest(pin=pin):
                result = self.preflight(commit)
                url = f"https://raw.githubusercontent.com/{PACKAGER}/{pin}/release.sh"
                self.assertIn(url, result.stdout.splitlines(), result.stderr)

    def test_rejects_invalid_pins_before_download(self):
        valid = workflow(PIN, PIN)
        for case, content in {
            "only package changed": workflow(OTHER_PIN, PIN),
            "only publish changed": workflow(PIN, OTHER_PIN),
            "shared tag": workflow("v2", "v2"),
            "shared short SHA": workflow(PIN[:7], PIN[:7]),
            "publish step missing": valid.replace(f"          {PACKAGER}@{PIN}", f"          actions/checkout@{PIN}"),
            "duplicate publish step": valid + f"      - uses: {PACKAGER}@{PIN}\n",
        }.items():
            with self.subTest(case=case):
                result = self.preflight(self.commit_workflow(content))
                self.assertNotEqual(result.returncode, 0)
                self.assertIn("BigWigs Packager", result.stderr)
                self.assertEqual(result.stdout, "")

    def test_release_workflow_allows_a_local_packager_download(self):
        release_workflow = SCRIPTS.parent / ".github/workflows/release.yml"
        result = self.preflight(self.commit_workflow(release_workflow.read_text()))
        self.assertRegex(
            result.stdout,
            rf"(?m)^https://raw\.githubusercontent\.com/{PACKAGER}/[0-9a-f]{{40}}/release\.sh$",
            result.stderr,
        )

    def package_fixture(self, source_version, packaged_version):
        toc = (
            f"## Author: jeglr\n## Version: {source_version}\n"
            "\n# Addon files\nCore.lua\nMinimap.lua\n"
        ).encode()
        addon = self.repo / "HoldThePull"
        (addon / "HoldThePull_Camelot.toc").write_bytes(toc)
        payload = {
            "LICENSE": b"Fixture license\n",
            "Libs/LICENSE.txt": b"Library license\n",
            "Libs/NOTICES.txt": b"Library notices\n",
            "Media/icon.tga": b"\x00\x01",
            "Media/compartment-icon.tga": b"\x00\x02",
            "Core.lua": b"return {}\n",
            "Minimap.lua": b"return nil\n",
        }
        with zipfile.ZipFile(self.archive, "w") as archive:
            for directory in ("HoldThePull/", "HoldThePull/Libs/", "HoldThePull/Media/"):
                archive.writestr(directory, b"")
            packaged_toc = toc.replace(b"@project-version@", packaged_version.encode())
            archive.writestr("HoldThePull/HoldThePull_Camelot.toc", packaged_toc)
            for name, content in payload.items():
                path = self.repo / name if name == "LICENSE" else addon / name
                path.parent.mkdir(parents=True, exist_ok=True)
                path.write_bytes(content)
                archive.writestr(f"HoldThePull/{name}", content)
        return self.commit_fixture()

    def test_build_from_a_tag_uses_the_tagged_source_and_version(self):
        tag = "v1.2.3"
        self.workflow.write_text(workflow(PIN, PIN))
        commit = self.package_fixture("@project-version@", tag)
        subprocess.run(
            ["git", "-c", "user.name=Test", "-c", "user.email=test@example.org",
             "-c", "tag.gpgSign=false", "tag", "-am", "Release fixture", tag],
            cwd=self.repo, check=True,
        )
        subprocess.run(["git", "tag", "v1.2.4"], cwd=self.repo, check=True)
        (self.repo / "HoldThePull/Core.lua").write_text("return false\n")
        head = self.commit_fixture()

        fixture = self.archive.rename(self.root / "fixture.zip")
        (self.root / "fixture-packager").write_text(
            "set -eu\n"
            f'test "$(git tag --points-at HEAD)" = "{tag}"\n'
            'mkdir -p "$5"\n'
            f'cp {shlex.quote(str(fixture))} "$5/package.zip"\n'
        )
        (self.root / "curl").write_text(
            '#!/bin/sh\nset -eu\nwhile [ "$1" != -o ]; do shift; done\n'
            'cp "$(dirname "$0")/fixture-packager" "$2"\n'
        )

        result = self.preflight(tag)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn(f"TOC version {tag},", result.stdout)
        self.assertIn(f"Source commit {commit}", result.stdout)
        self.assertTrue(self.archive.is_file())
        self.assertEqual(
            subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=self.repo, text=True).strip(),
            head,
        )

    def test_tracked_package_files_match_pkgmeta_and_toc(self):
        root = SCRIPTS.parent
        meta = yaml.safe_load((root / ".pkgmeta").read_text())
        self.assertEqual(meta["package-as"], "HoldThePull")
        self.assertEqual(meta["move-folders"], {"HoldThePull/HoldThePull": "HoldThePull"})
        self.assertEqual(meta["manual-changelog"], {"filename": "CHANGELOG.md", "markup-type": "markdown"})
        tracked = subprocess.check_output(["git", "ls-files", "-z"], cwd=root, text=True).split("\0")[:-1]
        ignored = {".editorconfig", ".gitattributes", ".gitignore", ".luacheckrc", ".pkgmeta", *meta["ignore"]}
        packaged = [path for path in tracked
                    if not any(path == name or path.startswith(name + "/") for name in ignored)]
        toc = "HoldThePull/HoldThePull_Camelot.toc"
        expected = ["LICENSE", toc, "HoldThePull/Libs/LICENSE.txt", "HoldThePull/Libs/NOTICES.txt",
                    "HoldThePull/Media/icon.tga", "HoldThePull/Media/compartment-icon.tga"]
        entries = (line.strip().replace("\\", "/") for line in (root / toc).read_text().splitlines())
        expected.extend("HoldThePull/" + line for line in entries if line and not line.startswith("#"))
        self.assertCountEqual(packaged, expected)

    def test_verify_version_counts_toc_entries(self):
        version = "1.2.3"
        commit = self.package_fixture("@project-version@", version)
        result = self.preflight(commit, "--verify-version", version)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("Verified 8 files under HoldThePull/ with 2 TOC load entries", result.stdout.splitlines())

    def test_directory_records_must_be_empty_before_integrity_check(self):
        commit = self.package_fixture("1.2.0", "1.2.0")
        with zipfile.ZipFile(self.archive) as package:
            members = [(entry, package.read(entry)) for entry in package.infolist()]
        with zipfile.ZipFile(self.archive, "w") as package:
            for entry, data in members:
                package.writestr(entry, b"fixture" if entry.filename == "HoldThePull/" else data)
        result = self.preflight(commit, "--verify-version", "1.2.0")
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("exceeds the source size", result.stderr)

    def test_altered_archives_are_rejected(self):
        commit = self.package_fixture("1.2.0", "1.2.0")
        with zipfile.ZipFile(self.archive) as package:
            members = [(entry.filename, package.read(entry)) for entry in package.infolist()]
        toc = "HoldThePull/HoldThePull_Camelot.toc"
        for name, old, new, error in (
            ("HoldThePull/Core.lua", b"{}", b"[]", "differs from the source blob for 'Core.lua'"),
            ("HoldThePull/Media/icon.tga", b"\x01", b"\x03", "differs from the source blob for 'Media/icon.tga'"),
            (toc, b"Core.lua", b"Cord.lua", "Packaged TOC differs from the source TOC"),
            ("HoldThePull/Extra.lua", None, b"", "Unexpected ['HoldThePull/Extra.lua']"),
        ):
            with self.subTest(name=name):
                with zipfile.ZipFile(self.archive, "w") as package:
                    for member, data in members:
                        package.writestr(member, data.replace(old, new) if member == name else data)
                    if old is None:
                        package.writestr(name, new)
                result = self.preflight(commit, "--verify-version", "1.2.0")
                self.assertNotEqual(result.returncode, 0)
                self.assertIn(error, result.stderr)

    def test_numeric_toc_version_accepts_matching_tags_and_commit_builds(self):
        rng = random.Random(0x1FE2263)
        for prefix_length in (7, rng.randrange(8, 40), 40):
            major, minor, patch = (rng.randrange(100) for _ in range(3))
            version = f"{major}.{minor}.{patch}"
            commit = self.package_fixture(version, version)
            prefix = commit[:prefix_length]
            foreign_prefix = ("1" if prefix[0] == "0" else "0") + prefix[1:]
            for source, build in ((commit, "v" + version), (commit, prefix), (prefix, commit)):
                with self.subTest(version=version, source=source, build=build):
                    result = self.preflight(source, "--verify-version", build)
                    self.assertEqual(result.returncode, 0, result.stderr)
                    self.assertIn(f"TOC version {version},", result.stdout)
                    self.assertIn(f"Source commit {commit}", result.stdout)
            for build in (f"v{major}.{minor}.{patch + 1}", foreign_prefix):
                with self.subTest(version=version, build=build):
                    result = self.preflight(commit, "--verify-version", build)
                    self.assertNotEqual(result.returncode, 0)
                    self.assertIn("TOC version does not match", result.stderr)


class CheckCommandTest(unittest.TestCase):
    def run_checks(self, *args, fail_at=""):
        with tempfile.TemporaryDirectory() as directory:
            files = re.search(r"expected_files=(\d+)", (SCRIPTS / "check.sh").read_text())[1]
            for tool in ("lua5.1", "luajit", "python3", "luacheck"):
                stub = Path(directory) / tool
                stub.write_text(f'#!/bin/sh\necho "{tool} $*"\nif [ "{tool} $*" = "$FAIL_AT" ]; then exit 42; fi\n'
                                f'echo "Total: 0 warnings / 0 errors in {files} files"\n')
                stub.chmod(0o755)
            return subprocess.run(["sh", SCRIPTS / "check.sh", *args], capture_output=True, text=True,
                                  env={**os.environ, "FAIL_AT": fail_at,
                                       "PATH": directory + os.pathsep + os.environ["PATH"]})

    def test_check_propagates_every_kind_of_failure(self):
        self.assertEqual(self.run_checks().returncode, 0)
        for command in ("lua5.1 tests/proofs/check.lua", "lua5.1 tests/proofs/warning.lua",
                        "lua5.1 tests/run.lua", "luajit tests/run.lua",
                        "luacheck --no-color --formatter default .", "python3 -B docs/art/check_assets.py",
                        "lua5.1 scripts/benchmark-events.lua 2"):
            with self.subTest(command=command):
                run = self.run_checks(fail_at=command)
                self.assertEqual(run.returncode, 42)
                self.assertTrue(run.stderr.endswith("FAILED (exit 42)\n"), run.stderr)

    def scheduled(self, run):
        return Counter(re.findall(r"^(lua5\.1|luajit|python3) (?:-B )?tests/(\S+\.(?:lua|py))$",
                                  run.stdout, re.MULTILINE))

    def test_check_runs_all_suites(self):
        helpers = {
            "client.lua", "generator.lua", "load-addon.lua", "marker-frames.lua",
            "minimap-api.lua", "sender-home.lua", "settings-api.lua",
        }
        tests = SCRIPTS.parent / "tests"
        suites = [path.name for path in tests.glob("*.lua") if path.name not in helpers]
        proofs = [f"proofs/{path.name}" for path in tests.glob("proofs/*.lua")]
        python = [("python3", path.name) for path in tests.glob("test_*.py")]
        for args, expected in (
            ((), [(engine, name) for engine in ("lua5.1", "luajit") for name in suites]
                + [("lua5.1", name) for name in proofs] + python),
            (("--lua", "lua5.1"), [("lua5.1", name) for name in suites + proofs]),
            (("--lua", "luajit"), [("luajit", name) for name in suites + proofs]),
            (("--proofs",), [("lua5.1", name) for name in proofs]),
        ):
            with self.subTest(args=args):
                run = self.run_checks(*args)
                self.assertEqual(run.returncode, 0, run.stderr)
                self.assertEqual(self.scheduled(run), Counter(expected))

    def test_check_rejects_empty_script_lua(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            repo = root / "repo"
            scripts_dir = repo / "scripts"
            scripts_dir.mkdir(parents=True)
            for name in ("HoldThePull", "tests", "docs"):
                (repo / name).symlink_to(SCRIPTS.parent / name)
            (scripts_dir / "check.sh").symlink_to(SCRIPTS / "check.sh")
            (scripts_dir / "benchmark-events.lua").write_text("")
            tools = root / "bin"
            tools.mkdir()
            files = re.search(r"expected_files=(\d+)", (SCRIPTS / "check.sh").read_text())[1]
            for tool in ("lua5.1", "luajit", "python3", "luacheck"):
                stub = tools / tool
                stub.write_text(f'#!/bin/sh\necho "Total: 0 warnings / 0 errors in {files} files"\n')
                stub.chmod(0o755)
            run = subprocess.run(
                ["sh", scripts_dir / "check.sh"],
                capture_output=True,
                text=True,
                env={**os.environ, "PATH": str(tools) + os.pathsep + os.environ["PATH"]},
            )
            self.assertNotEqual(run.returncode, 0)
            self.assertIn("missing or empty input scripts/benchmark-events.lua", run.stderr)

    @unittest.skipUnless(shutil.which("lua5.1"), "lua5.1 is not installed")
    def test_biscuit_benchmark_does_not_retain_fixture_logs(self):
        run = subprocess.run(
            ["lua5.1", SCRIPTS / "benchmark-events.lua", "200", "aura-biscuit"],
            capture_output=True,
            text=True,
            cwd=SCRIPTS.parent,
        )
        self.assertEqual(run.returncode, 0, run.stderr)
        rows = [line.split("\t") for line in run.stdout.splitlines() if line.startswith("aura-biscuit\t")]
        self.assertEqual(len(rows), 1, run.stdout)
        retained_per_event = float(rows[0][5])
        self.assertEqual(rows[0][6], "464 Hold/Done lines total")
        self.assertLess(retained_per_event, 10.0)


if __name__ == "__main__":
    unittest.main()
