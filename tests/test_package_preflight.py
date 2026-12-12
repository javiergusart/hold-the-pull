import os
from pathlib import Path
import random
import re
import runpy
import shlex
import shutil
import subprocess
import sys
import tempfile
import unittest
import zipfile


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
            f"## Author: javiergusart\n## Version: {source_version}\n"
            "\n# Addon files\nCore.lua\nMinimap.lua\n"
        ).encode()
        addon = self.repo / "HoldThePull"
        (addon / "HoldThePull_Camelot.toc").write_bytes(toc)
        payload = {
            "LICENSE": b"Fixture license\n",
            "Libs/LICENSE.txt": b"Library license\n",
            "Libs/NOTICES.txt": b"Library notices\n",
            "Media/icon.tga": b"\x00\x01",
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

    def test_verify_version_counts_toc_entries(self):
        version = "1.2.3"
        commit = self.package_fixture("@project-version@", version)
        result = self.preflight(commit, "--verify-version", version)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("Verified 7 files under HoldThePull/ with 2 TOC load entries", result.stdout.splitlines())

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
    def test_benchmark_runs_the_suites_declared_by_the_legacy_checkout(self):
        commands = runpy.run_path(str(SCRIPTS / "benchmark-suites.py"))["commands"]
        with tempfile.TemporaryDirectory() as directory:
            tree = Path(directory)
            runner = tree / "scripts/check.sh"
            runner.parent.mkdir()
            for names in ("run drink-alert", "run drink-alert break-finish whats-new"):
                with self.subTest(names=names):
                    runner.write_text(
                        "#!/bin/sh\n"
                        "if [ \"$1\" = --help ]; then echo 'Usage: check.sh [--proofs]'; exit; fi\n"
                        f"for suite in {names}; do\n  echo \"$suite\"\ndone\n"
                        "for proof in tests/proofs/check.lua; do\n  echo \"$proof\"\ndone\n"
                    )
                    runner.chmod(0o755)
                    paths = [f"tests/{name}.lua" for name in names.split()] + ["tests/proofs/check.lua"]
                    for engine in ("lua5.1", "luajit"):
                        self.assertEqual(commands(tree, engine), [[engine, path] for path in paths])

    def run_checks(self, fail_at=""):
        with tempfile.TemporaryDirectory() as directory:
            lua = Path(directory) / "lua5.1"
            lua.write_text('#!/bin/sh\necho "$1"\nif [ "$1" = "$FAIL_AT" ]; then exit 42; fi\n')
            lua.chmod(0o755)
            for tool, stub in (("luajit", "echo"), ("python3", "true"), ("luacheck", "false")):
                (Path(directory) / tool).symlink_to(shutil.which(stub))
            return subprocess.run(["sh", SCRIPTS / "check.sh"], capture_output=True, text=True,
                                  env={**os.environ, "FAIL_AT": fail_at,
                                       "PATH": directory + os.pathsep + os.environ["PATH"]})

    def test_check_propagates_proof_and_suite_failures(self):
        for path in ("tests/proofs/check.lua", "tests/run.lua"):
            with self.subTest(path=path):
                self.assertEqual(self.run_checks(path).returncode, 42)

    def test_help_matches_the_number_of_lua_suites(self):
        help_text = subprocess.check_output(["sh", SCRIPTS / "check.sh", "--help"], text=True)
        run = self.run_checks()
        suites = set(re.findall(r"^tests/[^/\s]+\.lua$", run.stdout, re.MULTILINE))
        self.assertTrue(suites, run.stderr)
        self.assertRegex(help_text.lower(), r"\bsuites?\b")
        words = ("zero one two three four five six seven eight nine ten eleven twelve thirteen "
                 "fourteen fifteen sixteen seventeen eighteen nineteen").split()
        numbers = {word: count for count, word in enumerate(words)}
        tens = "twenty thirty forty fifty sixty seventy eighty ninety".split()
        numbers.update({word: count * 10 for count, word in enumerate(tens, 2)})
        for count in re.findall(r"\b([\w-]+)(?: lua)? suites?\b", help_text.lower()):
            parts = count.split("-")
            if count.isdecimal() or all(part in numbers for part in parts):
                advertised = int(count) if count.isdecimal() else sum(numbers[part] for part in parts)
                self.assertEqual(advertised, len(suites), f"{help_text}\nScheduled suites: {sorted(suites)}")


if __name__ == "__main__":
    unittest.main()
