import json
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / 'tools' / 'risale'))
import build_risale_book as risale  # noqa: E402


def write_source(root: Path, text: str, toc: str, notes: str = '') -> None:
    folder = root / 'tm_tabiat'
    folder.mkdir(parents=True)
    (folder / 'text.txt').write_text(text, encoding='utf-8')
    (folder / 'toc.txt').write_text(toc, encoding='utf-8')
    (folder / 'footnotes.txt').write_text(notes, encoding='utf-8')


SAMPLE = (
    '#1\n~بِسْمِ اللّهِ|1@\n  `Giriş>\n   Ilki  \\Mahlasy,>bilen.\n (Bellik) \n'
    '#2\n Dowamy we soňy.\n'
)


class RisaleBuildTest(unittest.TestCase):
    def build(self, text=SAMPLE, toc='KITAP|1\n\tGiriş|1', notes='1|(Bellik)|Bellik: bir.'):
        with tempfile.TemporaryDirectory() as tmp:
            write_source(Path(tmp), text, toc, notes)
            return risale.build('tebigat', Path(tmp))

    def test_blocks_spans_notes_and_continuation(self):
        book = self.build()
        self.assertEqual(book['schema'], risale.SCHEMA)
        self.assertEqual(book['pageCount'], 2)
        first = book['pages'][0]['blocks']
        self.assertEqual([b['type'] for b in first], ['arabic', 'heading', 'paragraph'])
        self.assertEqual(first[2]['spans'], [
            {'text': 'Ilki  '},
            {'text': 'Mahlasy,', 'bold': True},
            {'text': 'bilen.'},
            {'note': 'p1-1'},
        ])
        self.assertFalse(first[2]['continues'])
        self.assertTrue(book['pages'][1]['blocks'][0]['continues'])
        self.assertEqual(book['notes'][0]['spans'], [{'text': 'Bellik: bir.'}])
        self.assertEqual(book['toc'][1], {'title': 'Giriş', 'level': 1, 'page': 1})

    def test_unknown_markup_fails_closed(self):
        with self.assertRaises(risale.SourceError):
            self.build(text='#1\n   £Sowal> näme?\n', toc='K|1', notes='')

    def test_dangling_or_unused_note_fails_closed(self):
        with self.assertRaises(risale.SourceError):
            self.build(notes='')
        with self.assertRaises(risale.SourceError):
            self.build(notes='1|(Bellik)|a\n2|(Bellik)|b')

    def test_page_gap_and_toc_range_fail_closed(self):
        with self.assertRaises(risale.SourceError):
            self.build(text='#1\n   a\n#3\n   b\n', toc='K|1', notes='')
        with self.assertRaises(risale.SourceError):
            self.build(toc='K|9')

    def test_committed_book_is_well_formed(self):
        book = json.loads((ROOT / 'assets/risale/tebigat.json').read_text(encoding='utf-8'))
        self.assertEqual(book['schema'], risale.SCHEMA)
        self.assertEqual([p['number'] for p in book['pages']],
                         list(range(1, book['pageCount'] + 1)))
        refs = [s['note'] for p in book['pages'] for b in p['blocks']
                for s in b.get('spans', ()) if 'note' in s]
        self.assertEqual(sorted(refs), sorted(n['id'] for n in book['notes']))

    def test_committed_book_matches_source_when_available(self):
        source = risale.DEFAULT_SOURCE
        if not (source / 'tm_tabiat' / 'text.txt').is_file():
            self.skipTest('Risale çeşmesi bu enjamda ýok')
        self.assertEqual(risale.main(['tebigat', '--source', str(source), '--check']), 0)


if __name__ == '__main__':
    unittest.main()
