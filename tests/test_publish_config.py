"""Check that the CurseForge publish job rejects a missing project ID or API key."""

import os
from pathlib import Path
import re
import subprocess
import tempfile
import unittest

import yaml


WORKFLOW = Path(__file__).resolve().parents[1] / ".github/workflows/release.yml"


class PublishConfigTest(unittest.TestCase):
    def test_manual_build_uses_the_packager_revision_from_both_jobs(self):
        guide = (WORKFLOW.parents[2] / "docs/curseforge.md").read_text()
        documented = re.findall(r"https://raw\.githubusercontent\.com/BigWigsMods/packager/([0-9a-f]{40})/release\.sh", guide)
        self.assertEqual(len(documented), 1)
        jobs = yaml.safe_load(WORKFLOW.read_text())["jobs"]
        for name in ("package", "publish-curseforge"):
            packagers = [step["uses"] for step in jobs[name]["steps"]
                         if step.get("uses", "").startswith("BigWigsMods/packager@")]
            self.assertEqual(packagers, ["BigWigsMods/packager@" + documented[0]], name)

    @classmethod
    def setUpClass(cls):
        steps = yaml.safe_load(WORKFLOW.read_text())["jobs"]["publish-curseforge"]["steps"]
        cls.script = next(step["run"] for step in steps if step.get("id") == "publish_config")

    def run_script(self, **config):
        with tempfile.TemporaryDirectory() as temp:
            output = Path(temp) / "output"
            output.touch()
            run = subprocess.run(
                ["bash", "-e", "-c", self.script],
                cwd=temp,
                env={
                    "PATH": os.environ["PATH"],
                    "GITHUB_OUTPUT": str(output),
                    "CURSEFORGE_PROJECT_ID": "123",
                    "CF_API_KEY_CONFIGURED": "true",
                    **config,
                },
                capture_output=True,
                text=True,
            )
            return run, output.read_text()

    def test_writes_project_id(self):
        run, output = self.run_script()
        self.assertEqual(run.returncode, 0, run.stderr)
        self.assertEqual(output, "project_id=123\n")

    def test_no_project_id(self):
        run, output = self.run_script(CURSEFORGE_PROJECT_ID="0")
        self.assertNotEqual(run.returncode, 0, run.stderr)
        self.assertIn("CURSEFORGE_PROJECT_ID", run.stderr)
        self.assertEqual(output, "")

    def test_no_upload_key(self):
        run, output = self.run_script(CF_API_KEY_CONFIGURED="false")
        self.assertNotEqual(run.returncode, 0, run.stderr)
        self.assertIn("CF_API_KEY", run.stderr)
        self.assertEqual(output, "")


if __name__ == "__main__":
    unittest.main()
