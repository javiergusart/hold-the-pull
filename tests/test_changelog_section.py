from pathlib import Path
import os
import re
import shutil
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
            timeout=10,
        )
        return run

    def test_decoy_dots_do_not_match(self):
        run = self.extract(
            "v1.0.0",
            "# Changelog\n\n## v1x0x0 — decoy\n\nDecoy body.\n\n## v1.0.0 — 5 December 2026\n\nReal body.\n",
        )
        self.assertEqual(run.returncode, 0, run.stderr)
        self.assertEqual(run.stdout, "## v1.0.0 — 5 December 2026\n\nReal body.\n")

    def test_heading_only_section_fails(self):
        for heading in ("", "###\n", "###\r\n", " ### Fixes\n", "   ### Fixes\n", "   ######\n"):
            with self.subTest(heading=heading):
                run = self.extract("v1.0.0", "## v1.0.0\n" + heading)
                self.assertNotEqual(run.returncode, 0)
                self.assertIn("no body", run.stderr)
                self.assertEqual(run.stdout, "")
        for body in ("    ### Code\n", "####### Text\n"):
            with self.subTest(body=body):
                run = self.extract("v1.0.0", "## v1.0.0\n" + body)
                self.assertEqual(run.returncode, 0, run.stderr)
                self.assertEqual(run.stdout, "## v1.0.0\n" + body)

    def test_missing_version_fails(self):
        run = self.extract("v9.9.9", "## v1.0.0\n\nBody.\n")
        self.assertNotEqual(run.returncode, 0)
        self.assertIn("No CHANGELOG section for v9.9.9", run.stderr)
        self.assertEqual(run.stdout, "")

    def test_duplicate_version_after_another_release_fails(self):
        text = "## v1.0.0\nFirst.\n\n## v0.9.0\nOlder.\n\n## v1.0.0\nSecond.\n"
        run = self.extract("v1.0.0", text)
        self.assertNotEqual(run.returncode, 0)
        self.assertIn("Duplicate CHANGELOG section for v1.0.0", run.stderr)
        self.assertEqual(run.stdout, "")

    def test_tabs_and_extra_spaces_in_release_headings_are_handled_uniformly(self):
        for newline in ("\n", "\r\n"):
            with self.subTest(newline=newline):
                notes = "## 1.3.0\n\nNotes for 1.3.0.\n\n"
                tabbed = (notes + "##\t1.2.0\n\nNotes for 1.2.0.\n").replace("\n", newline)
                run = self.extract("1.3.0", tabbed)
                self.assertEqual(run.returncode, 0, run.stderr)
                self.assertEqual(run.stdout, notes)

                tab_target = "##\t1.2.0\n\nNotes for 1.2.0.\n"
                run_tab = self.extract("1.2.0", tabbed)
                self.assertEqual(run_tab.returncode, 0, run_tab.stderr)
                self.assertEqual(run_tab.stdout, tab_target)

                bare = (notes + "##\nUnlabelled section.\n").replace("\n", newline)
                run_bare = self.extract("1.3.0", bare)
                self.assertEqual(run_bare.returncode, 0, run_bare.stderr)
                self.assertEqual(run_bare.stdout, notes)

                for duplicate_heading in ("##  1.3.0", "##\t1.3.0", "## \t 1.3.0 — 27 December 2026"):
                    dup_text = (f"## 1.3.0\nFirst.\n\n{duplicate_heading}\nSecond.\n").replace("\n", newline)
                    dup = self.extract("1.3.0", dup_text)
                    self.assertNotEqual(dup.returncode, 0, duplicate_heading)
                    self.assertIn("Duplicate CHANGELOG section for 1.3.0", dup.stderr)
                    self.assertEqual(dup.stdout, "")

        subheadings = "## 1.3.0\n\n### 1.3.0\nSubheading note.\n\n##1.2.0\nStill inside.\n\n"
        run_sub = self.extract("1.3.0", subheadings + "##\t1.2.0\nOutside.\n")
        self.assertEqual(run_sub.returncode, 0, run_sub.stderr)
        self.assertEqual(run_sub.stdout, subheadings)

    def test_prefix_collision_is_guarded(self):
        text = "## v1.0.0\n\nFirst.\n\n## v1.0.01\n\nSecond.\n"
        first = self.extract("v1.0.0", text)
        second = self.extract("v1.0.01", text)
        self.assertEqual(first.returncode, 0, first.stderr)
        self.assertEqual(second.returncode, 0, second.stderr)
        self.assertEqual(first.stdout, "## v1.0.0\n\nFirst.\n\n")
        self.assertEqual(second.stdout, "## v1.0.01\n\nSecond.\n")

    def test_version_headings_inside_fences_before_release_are_ignored(self):
        notes = "## v1.0.0\n\nReal notes.\n"
        examples = (
            "# Changelog\n\n"
            "```markdown\n## v1.0.0\nExample notes.\n```\n\n"
            "~~~markdown\n## v9.9.9\nExample notes.\n~~~\n\n"
        )
        for newline in ("\n", "\r\n"):
            with self.subTest(newline=newline):
                text = (examples + notes).replace("\n", newline)
                actual = self.extract("v1.0.0", text)
                missing = self.extract("v9.9.9", text)
                self.assertEqual(actual.returncode, 0, actual.stderr)
                self.assertEqual(actual.stdout, notes)
                self.assertEqual(missing.returncode, 1)
                self.assertIn("No CHANGELOG section for v9.9.9", missing.stderr)
                self.assertEqual(missing.stdout, "")

    def test_fenced_examples_are_preserved_until_the_next_real_release(self):
        for opening, closing, lookalikes in (
            ("  ````markdown", "   `````  ", ("```", "~~~~", "```` text", "    ````")),
            ("   ~~~~markdown", "  ~~~~~\t", ("~~~", "````", "~~~~ text", "    ~~~~")),
        ):
            with self.subTest(opening=opening):
                example = "".join(f"{line}\n## Example heading\n" for line in lookalikes)
                notes = (
                    "## v1.0.0\n\n"
                    f"{opening}\n{example}{closing}\n\n"
                    "Real notes after the example.\n\n"
                )
                text = notes + "## v0.9.0\n\nEarlier notes.\n"
                run = self.extract("v1.0.0", text)
                self.assertEqual(run.returncode, 0, run.stderr)
                self.assertEqual(run.stdout, notes)

    def test_non_opening_lines_do_not_hide_the_next_release(self):
        for line in ("    ```", "\t~~~", "```an `invalid` info string"):
            with self.subTest(line=line):
                notes = f"## v1.0.0\n\nReal notes.\n\n{line}\n\n"
                text = notes + "## v0.9.0\n\nEarlier notes.\n"
                run = self.extract("v1.0.0", text)
                self.assertEqual(run.returncode, 0, run.stderr)
                self.assertEqual(run.stdout, notes)

    def test_tab_indentation_is_preserved_without_hiding_the_next_section(self):
        for indent in (" \t", "\t\t", "\t" * 65536):
            with self.subTest(columns=len(indent)):
                notes = f"## v2\n\n- Example\n{indent}---\n  ~~~\n  example\n"
                result = self.extract("v2", notes + "## v1\nEarlier notes.\n")
                self.assertEqual(result.returncode, 0, result.stderr)
                self.assertEqual(result.stdout, notes)

    def test_unclosed_fence_keeps_example_headings_through_eof(self):
        notes = "## v1.0.0\n\n~~~markdown\n## v0.9.0\nExample notes.\n"
        run = self.extract("v1.0.0", notes)
        self.assertEqual(run.returncode, 0, run.stderr)
        self.assertEqual(run.stdout, notes)

    def test_list_item_examples_do_not_hide_the_following_release(self):
        notes = "## v1.1.0\n\nReal notes.\n"
        for example in (
            "- ```md\n  ## Example\n  ```\n",
            "1. ~~~\n   example\n   ~~~\n",
            "- Example\n\n  ```\n  example\n  ```\n",
            "- ```\n  unclosed within the list\n",
        ):
            with self.subTest(example=example):
                for before, inside in ((example, ""), ("", example)):
                    wanted = notes + inside
                    result = self.extract("v1.1.0", before + wanted + "## v1.0.0\nOld notes.\n")
                    self.assertEqual(result.returncode, 0, result.stderr)
                    self.assertEqual(result.stdout, wanted)

    def test_document_fences_after_separators_and_paragraph_continuations(self):
        notes = "## v2\nRelease note.\n\n"
        old = "## v1\nOld note.\n"
        for preceding in ("* * *", "- - -", "  *  *  *", "Paragraph\n2. continuation",
                          "Paragraph\n3) continuation"):
            example = preceding + "\n\n   ```md\n## Example\n   ```\n"
            with self.subTest(preceding=preceding):
                for before, inside in ((example, ""), ("", example)):
                    result = self.extract("v2", before + notes + inside + old)
                    self.assertEqual(result.returncode, 0, result.stderr)
                    self.assertEqual(result.stdout, notes + inside)

    @unittest.skipUnless(shutil.which("mawk"), "mawk is not installed")
    def test_fence_extraction_with_mawk(self):
        expected = "## v2\n~~~\n## Example\n~~~\n- Last note.\n"
        with tempfile.TemporaryDirectory() as directory:
            folder = Path(directory)
            (folder / "awk").symlink_to(shutil.which("mawk"))
            env = {**os.environ, "PATH": directory + os.pathsep + os.environ["PATH"]}
            changelog = folder / "CHANGELOG.md"
            changelog.write_text(expected + "##\tv1\n- Earlier.\n")
            result = subprocess.run(["sh", SCRIPT, "v2", changelog], capture_output=True, text=True, env=env)
            duplicate = folder / "DUPLICATE.md"
            duplicate.write_text("## v2\nFirst.\n\n##  v2\nSecond.\n")
            dup_result = subprocess.run(["sh", SCRIPT, "v2", duplicate], capture_output=True, text=True, env=env)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(result.stdout, expected)
        self.assertNotEqual(dup_result.returncode, 0)
        self.assertIn("Duplicate CHANGELOG section for v2", dup_result.stderr)

    def test_real_changelog_extracts_all_of_v1_3_0(self):
        lines = CHANGELOG.read_text(encoding="utf-8").splitlines()
        run = self.extract("v1.3.0", changelog=CHANGELOG)
        self.assertEqual(run.returncode, 0, run.stderr)
        expected = lines[lines.index("## v1.3.0"):lines.index("## v1.2.2")]
        self.assertEqual(run.stdout.splitlines(), expected)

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
            if re.match(r"^\s*scripts/changelog-section\.sh(?:\s|$)", line)
        ]

    def test_workflow_uses_the_script(self):
        workflow = yaml.safe_load(WORKFLOW.read_text())
        release_run = next(
            step["run"]
            for step in workflow["jobs"]["release"]["steps"]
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
