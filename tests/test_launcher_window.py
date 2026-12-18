"""Launcher window rule tests executed inside Hyprland's Lua runtime."""
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
MODULE = ROOT / "src/usr/share/argvus/hyprland/lua/launcher-window.lua"


@unittest.skipUnless(shutil.which("Hyprland"), "Hyprland is required")
class LauncherWindow(unittest.TestCase):
    def test_rule_follows_the_taskbar_edge(self):
        Path("/tmp/argvus").mkdir(exist_ok=True)
        with tempfile.TemporaryDirectory(prefix="lw-", dir="/tmp/argvus") as directory:
            environment = dict(os.environ, XDG_RUNTIME_DIR=directory,
                               HYPRLAND_INSTANCE_SIGNATURE="argvus-test",
                               ARGVUS_LAUNCHER_WINDOW_MODULE=str(MODULE))
            result = subprocess.run(["Hyprland", "--verify-config", "--config", str(ROOT / "tests/launcher_window.lua")],
                                    env=environment, capture_output=True, text=True, timeout=30)
            output = result.stdout + result.stderr
            self.assertEqual(result.returncode, 0, output)
            self.assertIn("launcher window assertions passed", output)
            self.assertIn("config ok", output)


if __name__ == "__main__":
    unittest.main()
