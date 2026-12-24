import json
import sys
import unittest
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / 'tools' / 'mushaf'))
import build_mushaf as mushaf  # noqa: E402


def synthetic_page() -> Image.Image:
    """Ak sahypa, köp gara/çal tekst we az mukdarda çap gyzyly."""
    image = Image.new('RGB', (400, 600), (255, 255, 255))
    draw = ImageDraw.Draw(image)
    for row in range(40):
        shade = 20 + (row * 6) % 200
        draw.rectangle([10, 10 + row * 14, 390, 18 + row * 14], fill=(shade, shade, shade))
        draw.rectangle([10, 18 + row * 14, 390, 20 + row * 14], fill=(shade, shade - 10, shade - 20))
    draw.rectangle([200, 300, 205, 305], fill=mushaf.PRINT_RED)
    return image


class PaletteTest(unittest.TestCase):
    def test_print_red_survives_colour_reduction(self):
        reduced = mushaf.reduce_colours(synthetic_page())
        self.assertEqual(reduced.getpixel((202, 302)), mushaf.PRINT_RED)

    def test_colour_count_stays_small(self):
        reduced = mushaf.reduce_colours(synthetic_page())
        self.assertLessEqual(len(reduced.getcolors(1 << 24)), mushaf.COLORS)


class ManifestTest(unittest.TestCase):
    # The pictures left the app on 2026-12-24 (docs/MUSHAF.md); the builder
    # stays for a later decision and is checked again once they are rebuilt.
    @unittest.skipUnless((ROOT / 'assets/mushaf/manifest.json').exists(),
                         'mushaf pictures removed 2026-12-24')
    def test_committed_manifest_records_the_red_palette(self):
        manifest = json.loads((ROOT / 'assets/mushaf/manifest.json').read_text(encoding='utf-8'))
        self.assertEqual(manifest['source']['printRed'], list(mushaf.PRINT_RED))
        self.assertEqual(len(manifest['pages']), 605)


if __name__ == '__main__':
    unittest.main()
