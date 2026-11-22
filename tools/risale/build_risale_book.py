#!/usr/bin/env python3
"""Risale-i Nur kitaplaryny risaleoku.com eksport formatyndan programmanyň
JSON görnüşine öwürýär.

Çeşme faýllary (text.txt, toc.txt, footnotes.txt) git-e girmeýär; olar
`RISALE_SOURCE_DIR` (bellenmedik bolsa ~/kuran-kitaphanasy-kaynak/risale)
içinde saklanýar. Önümçilik JSON-y bolsa assets/risale/<id>.json.

Tekst üýtgedilmeýär: diňe belgileme aýrylýar. Her gurluşdan soň çeşmäniň
belgilemesiz tekstiniň çykyşdaky tekst bilen harpma-harp gabat gelýändigi
barlanýar. Tanalmaýan belgileme duş gelse, gurluş togtaýar (fail-closed).

Ulanyş:
  python3 tools/risale/build_risale_book.py tebigat          # gur
  python3 tools/risale/build_risale_book.py tebigat --check  # diňe deňeşdir
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SCHEMA = 'kuran_kitaphanasy.risale.v1'
DEFAULT_SOURCE = Path.home() / 'kuran-kitaphanasy-kaynak' / 'risale'

# Programmadaky id -> çeşme açary we kitap maglumatlary.
BOOKS = {
    'tebigat': {
        'key': 'tm_tabiat',
        'title': 'Tebigat hakda hakykat',
        'author': 'Bediüzzaman Said Nursi',
    },
}

# Diňe şu kitaplarda barlanyp, manysy anyk bolan belgiler goldanylýar.
# Beýleki kitaplarda duş gelýän (€ £ ÷ < , § ∑ & ...) belgiler goşulanda
# olaryň manysy barlanyp, şu ýere aýratyn goşulmaly.
INLINE = re.compile(r'\\([^>\n]*)>|~([^|\n]*)\|(\d+)@|(\((?:Bellik(?: \d+)?)\))')
HEADING = re.compile(r'^`([^>`\n]+)>$')
PAGE = re.compile(r'^#(\d+)$')
BLOCK_ARABIC = re.compile(r'^~([^|\n]+)\|(\d+)@$')
NOTE_ANCHOR = re.compile(r'^\((Bellik(?: \d+)?)\)$')
UNKNOWN = re.compile(r'[`\\~|@>€£÷§∑&<{}\[\]﹜]')


class SourceError(ValueError):
    pass


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def parse_inline(text: str, where: str) -> list[dict]:
    spans: list[dict] = []
    pos = 0
    for m in INLINE.finditer(text):
        if m.start() > pos:
            spans.append({'text': text[pos:m.start()]})
        if m.group(1) is not None:
            if not m.group(1).strip():
                raise SourceError(f'{where}: boş galyň ýazgy')
            spans.append({'text': m.group(1), 'bold': True})
        elif m.group(2) is not None:
            spans.append({'text': m.group(2), 'arabic': True, 'ref': int(m.group(3))})
        else:
            spans.append({'noteLabel': m.group(4)})
        pos = m.end()
    if pos < len(text):
        spans.append({'text': text[pos:]})
    for span in spans:
        if 'text' in span and not span.get('arabic') and UNKNOWN.search(span['text']):
            raise SourceError(f'{where}: tanalmaýan belgileme: {span["text"][:80]!r}')
    return spans


def parse_text(lines: list[str]) -> list[dict]:
    pages: list[dict] = []
    for index, raw in enumerate(lines, 1):
        where = f'text.txt:{index}'
        line = raw.rstrip()
        if not line.strip():
            continue
        if m := PAGE.match(line):
            number = int(m.group(1))
            if number != len(pages) + 1:
                raise SourceError(f'{where}: sahypa {number} garaşylmady')
            pages.append({'number': number, 'blocks': []})
            continue
        if not pages:
            raise SourceError(f'{where}: sahypa belgisinden öň tekst')
        blocks = pages[-1]['blocks']
        indent = len(line) - len(line.lstrip(' '))
        body = line.strip()
        if m := BLOCK_ARABIC.match(body):
            blocks.append({'type': 'arabic', 'text': m.group(1), 'ref': int(m.group(2))})
        elif m := HEADING.match(body):
            blocks.append({'type': 'heading', 'text': m.group(1)})
        elif m := NOTE_ANCHOR.match(body):
            # Aýratyn setirdäki bellik belgisi öňündäki abzasa degişlidir.
            if not blocks or blocks[-1]['type'] != 'paragraph':
                raise SourceError(f'{where}: bellik belgisiniň abzasy ýok')
            blocks[-1]['spans'].append({'noteLabel': f'({m.group(1)})'})
        else:
            if indent == 0:
                raise SourceError(f'{where}: tanalmaýan setir: {body[:80]!r}')
            blocks.append({
                'type': 'paragraph',
                # Bir boşluk: öňki sahypadan dowam edýän abzas (başy içerik däl).
                'continues': indent == 1,
                'spans': parse_inline(body, where),
            })
    return pages


def parse_toc(lines: list[str], page_count: int) -> list[dict]:
    toc = []
    for index, raw in enumerate(lines, 1):
        line = raw.rstrip('\n')
        if not line.strip():
            continue
        level = len(line) - len(line.lstrip('\t'))
        title, sep, page = line.strip().rpartition('|')
        if not sep or not page.isdigit() or not title:
            raise SourceError(f'toc.txt:{index}: nädogry setir')
        if not 1 <= int(page) <= page_count:
            raise SourceError(f'toc.txt:{index}: sahypa çäkden daşarda')
        toc.append({'title': title, 'level': level, 'page': int(page)})
    return toc


def attach_notes(pages: list[dict], lines: list[str]) -> list[dict]:
    notes = []
    by_key: dict[tuple[int, str], str] = {}
    for index, raw in enumerate(lines, 1):
        line = raw.rstrip('\n')
        if not line.strip():
            continue
        parts = line.split('|', 2)
        if len(parts) != 3 or not parts[0].isdigit():
            raise SourceError(f'footnotes.txt:{index}: nädogry setir')
        page, label, text = int(parts[0]), parts[1], parts[2].rstrip()
        if (page, label) in by_key:
            raise SourceError(f'footnotes.txt:{index}: gaýtalanýan bellik')
        note_id = f'p{page}-{len([n for n in notes if n["page"] == page]) + 1}'
        by_key[(page, label)] = note_id
        notes.append({
            'id': note_id,
            'page': page,
            'label': label,
            'spans': parse_inline(text, f'footnotes.txt:{index}'),
        })
    used = set()
    for page in pages:
        for block in page['blocks']:
            for span in block.get('spans', ()):
                if 'noteLabel' in span:
                    key = (page['number'], span.pop('noteLabel'))
                    if key not in by_key:
                        raise SourceError(f'sahypa {key[0]}: {key[1]} belligi tapylmady')
                    if key in used:
                        raise SourceError(f'sahypa {key[0]}: {key[1]} iki gezek')
                    used.add(key)
                    span['note'] = by_key[key]
    if missing := set(by_key) - used:
        raise SourceError(f'tekstde salgylanylmaýan bellikler: {sorted(missing)}')
    return notes


def plain_source(text: str, notes: str) -> str:
    """Çeşmäniň belgilemesiz harplary (garaşsyz usul bilen)."""
    text = re.sub(r'^#\d+$', '', text, flags=re.M)
    text = re.sub(r'\((?:Bellik(?: \d+)?)\)', '', text)
    text = re.sub(r'\|\d+@', '', text)
    text = re.sub(r'[`\\~>]', '', text)
    notes = re.sub(r'^\d+\|[^|]*\|', '', notes, flags=re.M)
    notes = re.sub(r'\|\d+@', '', notes)
    notes = re.sub(r'[\\~>]', '', notes)
    return re.sub(r'\s+', '', text + notes)


def plain_output(book: dict) -> str:
    parts = []
    for page in book['pages']:
        for block in page['blocks']:
            parts.append(block.get('text', ''))
            parts.extend(s.get('text', '') for s in block.get('spans', ()))
    for note in book['notes']:
        parts.extend(s.get('text', '') for s in note['spans'])
    return re.sub(r'\s+', '', ''.join(parts))


def build(book_id: str, source_root: Path) -> dict:
    meta = BOOKS[book_id]
    folder = source_root / meta['key']
    files = {name: folder / f'{name}.txt' for name in ('text', 'toc', 'footnotes')}
    for name in ('text', 'toc'):
        if not files[name].is_file():
            raise SourceError(f'{files[name]} tapylmady')
    read = lambda name: files[name].read_text(encoding='utf-8') if files[name].is_file() else ''
    text, toc_text, notes_text = read('text'), read('toc'), read('footnotes')
    pages = parse_text(text.split('\n'))
    if not pages or any(not p['blocks'] for p in pages):
        raise SourceError('boş sahypa bar')
    notes = attach_notes(pages, notes_text.split('\n'))
    toc = parse_toc(toc_text.split('\n'), len(pages))
    catalog = source_root / 'catalog.json'
    catalog_version = None
    if catalog.is_file():
        for entry in json.loads(catalog.read_text(encoding='utf-8')):
            if entry.get('kind') == 'book' and entry['data'].get('key') == meta['key']:
                catalog_version = entry['data'].get('version')
                if entry['data'].get('last_page') != len(pages):
                    raise SourceError('katalogdaky sahypa sany gabat gelmeýär')
                for name, path in files.items():
                    expected = entry['data'].get('files', {}).get(name, {}).get('sha256')
                    if path.is_file() and expected and expected != sha256(path):
                        raise SourceError(f'{name}.txt katalogdaky SHA-256 bilen gabat gelmeýär')
    book = {
        'schema': SCHEMA,
        'id': book_id,
        'collection': 'Risale-i Nur',
        'title': meta['title'],
        'author': meta['author'],
        'language': 'tk',
        'source': {
            'provider': 'risaleoku.com',
            'key': meta['key'],
            'catalogVersion': catalog_version,
            'sha256': {n: sha256(p) for n, p in files.items() if p.is_file()},
        },
        'pageCount': len(pages),
        'toc': toc,
        'pages': pages,
        'notes': notes,
    }
    if plain_source(text, notes_text) != plain_output(book):
        raise SourceError('tekst saklanmady: çeşme bilen çykyş gabat gelmeýär')
    return book


def encode(book: dict) -> str:
    return json.dumps(book, ensure_ascii=False, separators=(',', ':')) + '\n'


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument('book', choices=sorted(BOOKS))
    parser.add_argument('--source', type=Path,
                        default=Path(os.environ.get('RISALE_SOURCE_DIR', DEFAULT_SOURCE)))
    parser.add_argument('--check', action='store_true')
    args = parser.parse_args(argv)
    out = ROOT / 'assets' / 'risale' / f'{args.book}.json'
    try:
        data = encode(build(args.book, args.source))
    except SourceError as error:
        print(f'ÝALŇYŞ: {error}', file=sys.stderr)
        return 1
    if args.check:
        same = out.is_file() and out.read_text(encoding='utf-8') == data
        print('gabat gelýär' if same else f'{out} köne ýa-da ýok')
        return 0 if same else 1
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text(data, encoding='utf-8')
    print(f'{out.relative_to(ROOT)} ({len(data.encode())} baýt)')
    return 0


if __name__ == '__main__':
    raise SystemExit(main())
