"""Focused failure-path tests; commands use the real GNU timeout utility."""
from pathlib import Path
import subprocess
import unittest

SCRIPT = Path(__file__).resolve().parents[1] / 'health_snapshot.sh'
# Load only setup and function definitions, without executing the live checks.
PRELUDE = SCRIPT.read_text().split("print_header '1. SYSTEM OVERVIEW'")[0]


class HealthSnapshotTests(unittest.TestCase):
    def check_case(self, command, expected, status):
        result = subprocess.run(
            ['/bin/bash'], input=PRELUDE + '\n' + command +
            '\nexit "$report_status"\n', text=True, capture_output=True,
            timeout=12,
        )
        self.assertEqual(result.returncode, status)
        self.assertIn(expected, result.stdout)
        self.assertNotIn('\x1b', result.stdout)

    def test_empty_service_result(self):
        self.check_case("run_check 'services' 'No failed services.' true",
                        'No failed services.', 0)

    def test_failure_is_not_a_healthy_result(self):
        self.check_case("run_check 'services' 'No failed services.' false",
                        'UNAVAILABLE: check failed (exit 1).', 1)

    def test_missing_executable(self):
        self.check_case("run_check 'test' '' nonexistent_health_test_command",
                        'UNAVAILABLE: check failed (exit 127).', 1)

    def test_control_characters_are_visible(self):
        self.check_case("run_check 'test' '' printf '\\033[2Jhello'",
                        '^[[2Jhello', 0)

    def test_timeout(self):
        self.check_case("run_check 'test' '' sleep 6",
                        'UNAVAILABLE: check failed (exit 124).', 1)

    def test_bash_syntax(self):
        result = subprocess.run(['/bin/bash', '-n', str(SCRIPT)],
                                capture_output=True, text=True)
        self.assertEqual(result.returncode, 0, result.stderr)


if __name__ == '__main__':
    unittest.main(verbosity=2)
