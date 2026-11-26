import importlib.util
import sys
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / 'tools' / 'kitaplar'))
import build_book as kitap  # noqa: E402


class HyphenTest(unittest.TestCase):
    VOCAB = {'bolmaly', 'ýa-da', 'ýa', 'da', 'hezzet', 'hormat', 'mesele', 'sine'}

    def join(self, prev, nxt):
        return kitap.join_hyphen(prev, nxt, self.VOCAB)

    def test_syllable_breaks_are_joined_and_counted(self):
        self.assertEqual(self.join('ýapyk bolma-', 'ly we'), ('ýapyk bolmaly we', 1))
        self.assertEqual(self.join('mesele-', 'sine gaty'), ('meselesine gaty', 1))

    def test_soft_hyphen_is_removed_without_counting(self):
        self.assertEqual(self.join('ora\xad', 'za'), ('oraza', 0))

    def test_real_hyphens_are_kept(self):
        self.assertEqual(self.join('255-', 'nji aýaty'), ('255-nji aýaty', 0))
        self.assertEqual(self.join('ýa-', 'da'), ('ýa-da', 0))
        self.assertEqual(self.join('hezzet-', 'hormat'), ('hezzet-hormat', 0))
        # Transliterasiýadaky arap artikly.
        self.assertEqual(self.join('«e’u:zü billä:hi mineş-', 'şeýta:nir'), ('«e’u:zü billä:hi mineş-şeýta:nir', 0))

    def test_plain_line_break_becomes_space(self):
        self.assertEqual(self.join('namaz', 'okamak'), ('namaz okamak', 0))


class TocTest(unittest.TestCase):
    def test_toc_line_parsing(self):
        m = kitap.TOC_LINE.match('Oraza aýy....................... 5')
        self.assertEqual((m.group('title'), m.group('page')), ('Oraza aýy', '5'))
        m = kitap.TOC_LINE.match('Täret .......................')
        self.assertEqual((m.group('title'), m.group('page')), ('Täret', None))
        self.assertIsNone(kitap.TOC_LINE.match('Oraza bozulanda kazasy alnyp (keffarat), jezasy'))


class CommittedBooksTest(unittest.TestCase):
    def test_committed_books_match_source_when_available(self):
        if importlib.util.find_spec('pymupdf') is None:
            self.skipTest('PyMuPDF bu enjamda ýok (tools/kitaplar/requirements.txt)')
        for book_id, book in kitap.BOOKS.items():
            if not (kitap.DEFAULT_SOURCE / book['file']).is_file():
                self.skipTest('Kitap çeşmesi bu enjamda ýok')
            built, images = kitap.build(book_id, kitap.DEFAULT_SOURCE)
            folder = kitap.OUT_DIR / book_id
            self.assertEqual((folder / 'book.json').read_text(encoding='utf-8'), kitap.encode(built))
            for name, blob in images.items():
                self.assertEqual((folder / name).read_bytes(), blob, name)


if __name__ == '__main__':
    unittest.main()
