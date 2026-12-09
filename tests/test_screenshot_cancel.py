"""Regional screenshots must open Satty only when hyprshot produced an image."""
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
SCRIPT = ROOT / "src/usr/share/argvus/hyprland/sh/hypr-screenshot.sh"

# Fake hyprshot: writes the image only when FAKE_HYPRSHOT_CREATE=1 (a completed
# selection); a cancelled selection (Esc) leaves no file behind.
FAKE_HYPRSHOT = """#!/bin/sh
while [ $# -gt 0 ]; do
  case "$1" in
    -o) out_dir="$2"; shift 2 ;;
    -f) name="$2"; shift 2 ;;
    *) shift ;;
  esac
done
if [ "${FAKE_HYPRSHOT_CREATE:-0}" = 1 ]; then
  printf 'png' > "$out_dir/$name"
fi
exit 0
"""

FAKE_SATTY = """#!/bin/sh
printf '%s\\n' "$*" >> "$SATTY_LOG"
exit 0
"""

FAKE_XDG_USER_DIR = """#!/bin/sh
echo "$HOME/Pictures"
"""

# Minimal bootstrap: only the translation helper used by the screenshot script.
STUB_BOOTSTRAP = """argvus_tr() {
  case "$2" in
    screenshot.folder.images) echo "Screenshots" ;;
    screenshot.filename.image) echo "Screenshot" ;;
    *) echo "$2" ;;
  esac
}
"""


@unittest.skipUnless(shutil.which("sh"), "requires sh")
class ScreenshotCancelTest(unittest.TestCase):
    def setUp(self):
        Path("/tmp/argvus").mkdir(exist_ok=True)
        self._dir = tempfile.TemporaryDirectory(prefix="shot-", dir="/tmp/argvus")
        self.root = Path(self._dir.name)
        self.home = self.root / "home"
        self.bin = self.root / "bin"
        self.home.mkdir()
        self.bin.mkdir()
        self.log = self.root / "satty.log"
        self.bootstrap = self.root / "bootstrap.sh"
        self.bootstrap.write_text(STUB_BOOTSTRAP, encoding="utf-8")
        for name, body in (("hyprshot", FAKE_HYPRSHOT), ("satty", FAKE_SATTY),
                           ("xdg-user-dir", FAKE_XDG_USER_DIR)):
            tool = self.bin / name
            tool.write_text(body, encoding="utf-8")
            tool.chmod(0o755)

    def tearDown(self):
        self._dir.cleanup()

    def run_region(self, create_image):
        environment = {
            "PATH": f"{self.bin}:/usr/bin:/bin",
            "HOME": str(self.home),
            "ARGVUS_BOOTSTRAP": str(self.bootstrap),
            "SATTY_LOG": str(self.log),
            "FAKE_HYPRSHOT_CREATE": "1" if create_image else "0",
        }
        return subprocess.run(["sh", str(SCRIPT), "--image-region"], env=environment,
                              capture_output=True, text=True, timeout=30)

    def satty_calls(self):
        if not self.log.exists():
            return []
        return self.log.read_text(encoding="utf-8").splitlines()

    def test_cancelled_selection_does_not_open_satty(self):
        result = self.run_region(create_image=False)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(self.satty_calls(), [])

    def test_completed_selection_opens_satty_with_the_saved_image(self):
        result = self.run_region(create_image=True)
        self.assertEqual(result.returncode, 0, result.stderr)
        image = self.home / "Pictures" / "Screenshots"
        saved = sorted(image.glob("Screenshot *.png"))
        self.assertEqual(len(saved), 1)
        self.assertEqual(self.satty_calls(), [f"--filename {saved[0]}"])


if __name__ == "__main__":
    unittest.main()
