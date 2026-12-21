import subprocess
import unittest
from pathlib import Path


FUNCTIONS = Path(__file__).resolve().parents[1] / "packaging/arch/common/functions.sh"


class HyprlandPackageTest(unittest.TestCase):
    def run_pin(self, headers):
        script = r'''
source "$1"
headers="$2"
pacman() { printf '%s\n' 'hyprland 0.57.2-5'; }
pkg-config() { printf '%s\n' "$headers"; }
depends=('argvus' 'hyprland>=0.57.0' 'jq')
arch_pin_hyprland_dependency || exit 1
printf '%s\n' "${depends[@]}"
'''
        return subprocess.run(
            ["bash", "-c", script, "bash", str(FUNCTIONS), headers],
            capture_output=True, text=True, check=False,
        )

    def test_pins_full_installed_package_version(self):
        result = self.run_pin("0.57.2")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(result.stdout.splitlines(), ["argvus", "hyprland=0.57.2-5", "jq"])

    def test_rejects_mismatched_headers(self):
        result = self.run_pin("0.57.0")
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("do not match", result.stderr)


if __name__ == "__main__":
    unittest.main()
