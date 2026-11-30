import os
from pathlib import Path
import subprocess
import tempfile
import time
import unittest


SCRIPT = Path(__file__).resolve().parents[1] / "scripts" / "check-borgmatic.sh"


class BorgmaticMonitorTest(unittest.TestCase):
    def setUp(self):
        self.directory = tempfile.TemporaryDirectory()
        self.addCleanup(self.directory.cleanup)
        self.root = Path(self.directory.name)
        systemctl = self.root / "systemctl"
        systemctl.write_text(
            '#!/bin/sh\n'
            'if [ "$2" = "${FAIL_UNIT:-}" ]; then echo exit-code; '
            'else echo "$MONITOR_RESULT"; fi\n'
        )
        systemctl.chmod(0o755)
        self.stamp = self.root / "last-success"
        self.env = os.environ | {
            "PATH": f"{self.root}:{os.environ['PATH']}",
            "MONITOR_RESULT": "success",
        }

    def check(self):
        return subprocess.run(
            ["bash", str(SCRIPT), str(self.stamp)],
            env=self.env,
            capture_output=True,
            text=True,
            check=False,
        )

    def test_missing_success_is_failure(self):
        result = self.check()
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("No successful Borgmatic run", result.stderr)

    def test_recent_success(self):
        self.stamp.touch()
        self.assertEqual(self.check().returncode, 0)

    def test_failed_service_is_not_hidden_by_recent_success(self):
        self.stamp.touch()
        self.env["MONITOR_RESULT"] = "exit-code"
        result = self.check()
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("exit-code", result.stderr)

    def test_failed_database_dump_is_reported(self):
        self.stamp.touch()
        self.env["BORGMATIC_CHECK_UNITS"] = "postgresqlBackup.service"
        self.env["FAIL_UNIT"] = "postgresqlBackup.service"
        result = self.check()
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("postgresqlBackup.service last result: exit-code", result.stderr)

    def test_stale_and_future_success_are_failures(self):
        self.stamp.touch()
        for timestamp in (time.time() - 259201, time.time() + 3600):
            with self.subTest(timestamp=timestamp):
                os.utime(self.stamp, (timestamp, timestamp))
                result = self.check()
                self.assertNotEqual(result.returncode, 0)
                self.assertIn("invalid or stale timestamp", result.stderr)


if __name__ == "__main__":
    unittest.main()
