import subprocess
import sys
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


class StoreTextsTest(unittest.TestCase):
    def test_store_texts_fit_play_limits(self):
        run = subprocess.run(
            [sys.executable, str(ROOT / 'tools/release/check_store_texts.py')],
            capture_output=True, text=True,
        )
        self.assertEqual(run.returncode, 0, run.stdout + run.stderr)
        self.assertIn('Tam açıklama', run.stdout)


if __name__ == '__main__':
    unittest.main()
