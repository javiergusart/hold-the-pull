"""Check that scripts/changelog-section.sh extracts one version literally."""

from pathlib import Path
import re
import subprocess
import tempfile
import unittest

import yaml


ROOT = Path(__file__).resolve().parents[1]
SCRIPT = ROOT / "scripts/changelog-section.sh"
CHANGELOG = ROOT / "CHANGELOG.md"
WORKFLOW = ROOT / ".github/workflows/release.yml"


class ChangelogSectionTest(unittest.TestCase):
    def extract(self, version, text=None, changelog=None):
        if changelog is None:
            with tempfile.NamedTemporaryFile("w", suffix=".md", delete=False) as handle:
                handle.write(text)
                changelog = Path(handle.name)
            self.addCleanup(changelog.unlink)
        run = subprocess.run(
            ["sh", SCRIPT, version, str(changelog)],
            capture_output=True,
            text=True,
        )
        return run

    def test_decoy_dots_do_not_match(self):
        run = self.extract(
            "v1.0.0",
            "# Changelog\n\n## v1x0x0 — decoy\n\nDecoy body.\n\n## v1.0.0 — 5 December 2026\n\nReal body.\n",
        )
        self.assertEqual(run.returncode, 0, run.stderr)
        self.assertEqual(run.stdout, "## v1.0.0 — 5 December 2026\n\nReal body.\n")
        self.assertNotIn("v1x0x0", run.stdout)
        self.assertNotIn("Decoy", run.stdout)

    def test_heading_only_section_fails(self):
        run = self.extract("v1.0.0", "## v1.0.0\n")
        self.assertNotEqual(run.returncode, 0)
        self.assertIn("no body", run.stderr)
        self.assertEqual(run.stdout, "")

    def test_missing_version_fails(self):
        run = self.extract("v9.9.9", "## v1.0.0\n\nBody.\n")
        self.assertNotEqual(run.returncode, 0)
        self.assertIn("No CHANGELOG section for v9.9.9", run.stderr)
        self.assertEqual(run.stdout, "")

    def test_prefix_collision_is_guarded(self):
        text = "## v1.0.0\n\nFirst.\n\n## v1.0.01\n\nSecond.\n"
        first = self.extract("v1.0.0", text)
        second = self.extract("v1.0.01", text)
        self.assertEqual(first.returncode, 0, first.stderr)
        self.assertEqual(second.returncode, 0, second.stderr)
        self.assertEqual(first.stdout, "## v1.0.0\n\nFirst.\n\n")
        self.assertEqual(second.stdout, "## v1.0.01\n\nSecond.\n")
        self.assertNotIn("v1.0.01", first.stdout)
        self.assertNotIn("First.", second.stdout)

    def test_real_changelog_extracts_v1_0_0(self):
        run = self.extract("v1.0.0", changelog=CHANGELOG)
        self.assertEqual(run.returncode, 0, run.stderr)
        self.assertTrue(run.stdout.startswith("## v1.0.0 — 5 December 2026\n"))
        self.assertIn("First public release", run.stdout)
        self.assertNotIn("# Changelog\n", run.stdout)

    def active_invocations(self, text):
        return [
            line
            for line in text.splitlines()
            if re.match(r"^\s*scripts/changelog-section.sh(?:\s|$)", line)
        ]

    def test_guarded_invocation_is_not_counted(self):
        self.assertEqual(self.active_invocations("false && scripts/changelog-section.sh\n"), [])
        self.assertEqual(self.active_invocations("  # scripts/changelog-section.sh\n"), [])
        self.assertEqual(
            len(self.active_invocations('  scripts/changelog-section.sh "$GITHUB_REF_NAME" CHANGELOG.md\n')),
            1,
        )

    def test_workflow_uses_the_script(self):
        raw = WORKFLOW.read_text()
        self.assertNotIn("$0 ~", raw)
        workflow = yaml.safe_load(raw)
        release_run = next(
            step["run"]
            for step in workflow["jobs"]["package"]["steps"]
            if step.get("name") == "Create a GitHub Release"
        )
        notes_run = next(
            step["run"]
            for step in workflow["jobs"]["publish-curseforge"]["steps"]
            if step.get("name") == "Limit the changelog to this tag"
        )
        self.assertEqual(len(self.active_invocations(release_run)), 1)
        self.assertEqual(len(self.active_invocations(notes_run)), 1)


if __name__ == "__main__":
    unittest.main()
