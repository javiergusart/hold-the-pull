import os
from pathlib import Path
import subprocess
import tempfile
import unittest

import yaml


WORKFLOW = Path(__file__).resolve().parents[1] / ".github/workflows/release.yml"


class PublishConfigTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.workflow = yaml.safe_load(WORKFLOW.read_text())
        steps = cls.workflow["jobs"]["publish-curseforge"]["steps"]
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

    def test_only_release_can_write_contents(self):
        default = self.workflow["permissions"]
        self.assertEqual(default, {"contents": "read"})
        overrides = {name: job["permissions"] for name, job in self.workflow["jobs"].items()
                     if job.get("permissions", default) != default}
        self.assertEqual(overrides, {"release": {"contents": "write"}})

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
