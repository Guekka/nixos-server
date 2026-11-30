import os
from pathlib import Path
import subprocess
import tempfile
import unittest


SCRIPT = Path(__file__).resolve().parents[1] / "scripts" / "monitor-borgmatic.sh"
URL = "https://hc-ping.com/12345678-1234-1234-1234-123456789abc"


class HealthchecksMonitorTest(unittest.TestCase):
    def setUp(self):
        self.directory = tempfile.TemporaryDirectory()
        self.addCleanup(self.directory.cleanup)
        self.root = Path(self.directory.name)
        self.check_script = self.root / "check.sh"
        self.check_script.write_text('exit "$CHECK_STATUS"\n')
        curl = self.root / "curl"
        curl.write_text(
            '#!/bin/sh\n'
            'printf "%s\\n" "$@" > "$CURL_ARGS"\n'
            'cat > "$CURL_CONFIG"\n'
            'printf "%s" "$CURL_RESPONSE"\n'
            'exit "$CURL_STATUS"\n'
        )
        curl.chmod(0o755)
        self.url_file = self.root / "url"
        self.url_file.write_text(URL + "\n")
        self.config = self.root / "curl-config"
        self.args = self.root / "curl-args"
        self.env = os.environ | {
            "PATH": f"{self.root}:{os.environ['PATH']}",
            "CHECK_STATUS": "0",
            "CURL_STATUS": "0",
            "CURL_RESPONSE": "OK",
            "CURL_ARGS": str(self.args),
            "CURL_CONFIG": str(self.config),
        }

    def run_monitor(self):
        return subprocess.run(
            ["bash", str(SCRIPT), str(self.check_script), "stamp", str(self.url_file)],
            env=self.env,
            capture_output=True,
            text=True,
            check=False,
        )

    def test_success_and_failure_ping_without_url_in_arguments(self):
        for check_status, suffix in (("0", ""), ("1", "/fail")):
            with self.subTest(check_status=check_status):
                self.env["CHECK_STATUS"] = check_status
                result = self.run_monitor()
                self.assertEqual(result.returncode, int(check_status))
                self.assertEqual(self.config.read_text(), f'url = "{URL}{suffix}"\n')
                self.assertNotIn(URL, self.args.read_text())
                self.assertNotIn(URL, result.stdout + result.stderr)

    def test_invalid_or_missing_url_fails_without_ping(self):
        for content in ("", "https://example.com/token", URL + '"\n'):
            with self.subTest(content=content):
                self.url_file.write_text(content)
                self.assertNotEqual(self.run_monitor().returncode, 0)
                self.assertFalse(self.config.exists())
        self.url_file.unlink()
        self.assertNotEqual(self.run_monitor().returncode, 0)
        self.assertFalse(self.config.exists())

    def test_ping_failure_or_unrecognized_acknowledgment_fails(self):
        for status, response in (("1", ""), ("0", "OK (not found)"), ("0", "OK (rate limited)")):
            with self.subTest(status=status, response=response):
                self.env["CURL_STATUS"] = status
                self.env["CURL_RESPONSE"] = response
                result = self.run_monitor()
                self.assertNotEqual(result.returncode, 0)
                self.assertNotIn(URL, result.stdout + result.stderr)


if __name__ == "__main__":
    unittest.main()
