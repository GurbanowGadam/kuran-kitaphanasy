#!/usr/bin/env python3
"""Namaz/oraza kitaplaryny çeşme PDF-den programmanyň JSON görnüşine öwürýär.

Çeşme PDF-ler git-e girmeýär: `KITAP_SOURCE_DIR` (bellenmedik bolsa
~/kuran-kitaphanasy-kaynak/namaz). Önüm: assets/kitaplar/<id>/book.json we
şol bukjadaky suratlar.

Düzgünler (fail-closed):
- Türkmençe tekst üýtgedilmeýär. Diňe setir soňundaky bogun bölüji
  defisler aýrylýar, boşluklar birleşdirilýär we PDF-iň galyň şriftindäki
  ToUnicode ýalňyşy (baş harplaryň kiçi harp bolup okalmagy) glif belgisi
  boýunça düzedilýär (diňe harp ululygy; başga harp çalşylmaýar).
- Arapça tekst PDF-den tekst hökmünde dogry alynmaýar (harakatlar bozulýar),
  şonuň üçin her arapça setir/ýazgy PDF-iň özünden kesilen surat bolup
  berilýär. Çaklama arapça tekst ýazylmaýar.
- Her sahypada çeşmäniň harplary (arapça däl) çykyşdaky harplar bilen
  sanlary boýunça deňeşdirilýär; gabat gelmese gurluş togtaýar.

Ulanyş (PyMuPDF we Pillow gerek: tools/kitaplar/requirements.txt):
  python3 tools/kitaplar/build_book.py namaz           # gur
  python3 tools/kitaplar/build_book.py namaz --check   # diňe deňeşdir
"""
from __future__ import annotations

import argparse
import collections
import hashlib
import io
import json
import os
import re
import statistics
import sys
import unicodedata
from dataclasses import dataclass, field
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SCHEMA = 'kuran_kitaphanasy.book.v1'
DEFAULT_SOURCE = Path.home() / 'kuran-kitaphanasy-kaynak' / 'namaz'
OUT_DIR = ROOT / 'assets' / 'kitaplar'

BOOKS = {
    'namaz': {
        'file': 'namaz_kitaby.pdf',
        'sha256': '4713a33cf49c52ded15163a98b53fe91589d5db6519ca4fd53b5c1a5f3d2b214',
        'title': 'Namaz kitaby',
        'author': 'Türkmenistanyň Müftüsiniň müdiriýeti',
        'publisher': 'Türkmen döwlet neşirýat gullugy',
        'year': 2013,
        # Galyň şriftiň ToUnicode kartasy baş harplary kiçi harp edip berýär.
        'caseFixFonts': ['TimesNewRomanPS-BoldMT', 'TimesNewRomanPSMT'],
        'caseFixReference': 'TimesNewRomanPSMT',
        # Times New Roman glif 277 = "Ň" (oraza PDF-indäki şol şrift muny dogry
        # berýär); bu PDF ony iki şriftde-de "ň" diýip ýalňyş görkezýär.
        'glyphOverrides': {277: 'Ň'},
        # Basylan mazmundaky at -> kitapdaky sözbaşy (kitabyň öz tapawutlary).
        'tocAliases': {
            'Namaz wagtlary barada': 'Namazlaryň wagtlary',
            '5. Namazyň içinde haram bolan amallar': 'Namazyň içinde edilmesi haram',
        },
        # Mazmunyň derejeleri kitabyň sözbaşy görnüşlerinden (assign_levels).
        'tocLevels': 'styles',
        # Basylan mazmunda bar, emma kitapda şeýle sözbaşy ýok.
        'tocOmit': ['Gündelik durmuşda okalýan dogalar'],
        # Basylan "Mazmuny" sahypalarynda sahypa belgisi ýok; programmada
        # basyp bolýan mazmun bilen çalşylýar.
        'tocPages': [182, 183, 184, 185],
    },
    'oraza': {
        'file': 'oraza_kitaby.pdf',
        'sha256': '17c59eb4057f715903a177a7811816febdd1a87a750269d69275463849065b4f',
        'title': 'Oraza kitaby',
        'author': 'Türkmenistanyň Müftüsiniň müdiriýeti',
        'publisher': 'Türkmen döwlet neşirýat gullugy',
        'year': 2019,
        'caseFixFonts': [],
        'caseFixReference': None,
        'tocPages': [124, 125],
        # Ähli sözbaşylar birmeňzeş (16 pt galyň, ortada): kitap bir derejeli.
        'tocLevels': 'flat',
        # Çap maglumatyndaky "1/16" ýaly ýokary sanlar bellik belgisi däl.
        'plainSupPages': [127],
    },
}

ARABIC_RE = re.compile('[؀-ۿݐ-ݿࢠ-ࣿﭐ-﷿ﹰ-﻿]')
INK_ZOOM = 3.0      # arapça ýazgylar: 216 dpi
PHOTO_ZOOM = 2.0    # suratlar: 144 dpi


class SourceError(ValueError):
    pass


def sha256_bytes(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


# --------------------------------------------------------------------------
# Çykaryş modeli


@dataclass
class Span:
    text: str
    font: str
    size: float
    bold: bool
    italic: bool
    bbox: tuple
    origin_y: float

    @property
    def arabic(self) -> bool:
        return 'Arabic' in self.font or bool(ARABIC_RE.search(self.text))


@dataclass
class Line:
    spans: list
    bbox: tuple

    @property
    def text(self) -> str:
        return ''.join(s.text for s in self.spans)

    @property
    def x0(self):
        return self.bbox[0]

    @property
    def x1(self):
        return self.bbox[2]

    @property
    def y0(self):
        return self.bbox[1]

    @property
    def y1(self):
        return self.bbox[3]

    @property
    def arabic(self) -> bool:
        return any(s.arabic for s in self.spans if s.text.strip())

    @property
    def main_size(self) -> float:
        sizes = collections.Counter()
        for s in self.spans:
            sizes[round(s.size, 1)] += len(s.text.strip())
        return sizes.most_common(1)[0][0] if sizes else 0

    @property
    def all_bold(self) -> bool:
        real = [s for s in self.spans if s.text.strip()]
        return bool(real) and all(s.bold for s in real)


@dataclass
class Region:
    """Surat bolup kesilýän ýer (arapça ýazgy ýa-da fotosurat)."""

    kind: str  # 'ink' | 'photo'
    rect: list
    lines: list = field(default_factory=list)
    # Dipnot suraty: belginiň we çyzygyň daşynda galmaly.
    min_x: float | None = None
    min_y: float | None = None


def case_fix_table(doc, reference_font: str) -> dict:
    table = collections.defaultdict(collections.Counter)
    for page in doc:
        for trace in page.get_texttrace():
            if trace['font'] != reference_font:
                continue
            for ch in trace['chars']:
                table[ch[1]][chr(ch[0])] += 1
    return {gid: cs.most_common(1)[0][0] for gid, cs in table.items() if len(cs) == 1 and gid >= 0}


def extract_lines(page, book: dict, fix: dict) -> tuple[list, list]:
    """Sahypanyň setirleri we suratlarynyň gutulary."""
    import pymupdf
    fix_fonts = set(book['caseFixFonts'])
    gid_at = {}
    if fix_fonts:
        for trace in page.get_texttrace():
            if trace['font'] in fix_fonts:
                for ch in trace['chars']:
                    gid_at[(round(ch[2][0], 1), round(ch[2][1], 1))] = ch[1]

    raw = page.get_text('rawdict', flags=pymupdf.TEXTFLAGS_RAWDICT | pymupdf.TEXT_PRESERVE_IMAGES)
    images = []
    lines = []
    for block in raw['blocks']:
        if block['type'] == 1:
            images.append(tuple(block['bbox']))
            continue
        for line in block['lines']:
            spans = []
            for s in line['spans']:
                chars = []
                for c in s['chars']:
                    ch = c['c']
                    if s['font'] in fix_fonts:
                        gid = gid_at.get((round(c['origin'][0], 1), round(c['origin'][1], 1)))
                        good = fix.get(gid)
                        # Diňe harp ululygy düzedilýär; başga tapawut bolsa
                        # (mysal: birleşen glif) çeşme harpy galýar.
                        if good and good != ch and good.lower() == ch.lower():
                            ch = good
                    chars.append(ch)
                text = ''.join(chars)
                if not text:
                    continue
                font = s['font']
                spans.append(Span(
                    text=text,
                    font=font,
                    size=s['size'],
                    bold='Bold' in font or bool(s['flags'] & 16),
                    italic='Italic' in font,
                    bbox=tuple(s['bbox']),
                    origin_y=s['origin'][1],
                ))
            if spans and ''.join(sp.text for sp in spans).strip():
                lines.append(Line(spans, tuple(line['bbox'])))
    return merge_same_baseline(lines), images


def merge_same_baseline(lines: list) -> list:
    """Bir esasy çyzykdaky aýry setirleri (mysal: dipnot belgisi + teksti) birleşdirýär."""
    lines = sorted(lines, key=lambda l: (round(l.y1), l.x0))
    out: list = []
    for line in lines:
        prev = out[-1] if out else None
        if (
            prev is not None
            and not prev.arabic and not line.arabic
            and abs(base(prev) - base(line)) < 1.6
            and line.x0 >= prev.x1 - 1
        ):
            prev.spans.extend(line.spans)
            prev.bbox = (prev.x0, min(prev.y0, line.y0), line.x1, max(prev.y1, line.y1))
        else:
            out.append(line)
    return out


def base(line: Line) -> float:
    big = max(line.spans, key=lambda s: s.size)
    return big.origin_y


# --------------------------------------------------------------------------
# Sahypa derňewi


@dataclass
class Metrics:
    body: float
    left: float
    right: float
    indent: float


def book_metrics(pages_lines: list) -> Metrics:
    sizes = collections.Counter()
    for lines in pages_lines:
        for l in lines:
            if not l.arabic:
                sizes[l.main_size] += len(l.text)
    body = sizes.most_common(1)[0][0]
    lefts = collections.Counter()
    rights = collections.Counter()
    for lines in pages_lines:
        for l in lines:
            if not l.arabic and l.main_size == body:
                lefts[round(l.x0)] += 1
                rights[round(l.x1)] += 1
    left = lefts.most_common(1)[0][0]
    right = max(r for r, n in rights.items() if n >= 20)
    indents = collections.Counter()
    for lines in pages_lines:
        for l in lines:
            if not l.arabic and l.main_size == body and 8 < l.x0 - left < 45:
                indents[round(l.x0 - left)] += 1
    indent = indents.most_common(1)[0][0]
    return Metrics(body=body, left=left, right=right, indent=indent)


def is_page_number(line: Line, page, number: int) -> bool:
    t = line.text.strip()
    return line.y0 > page.rect.height * 0.86 and t.isdigit() and int(t) == number


def is_sup(span: Span, line: Line, m: Metrics) -> bool:
    if getattr(m, 'plain_sup', False):
        return False
    t = span.text.strip()
    return bool(t) and t.isdigit() and span.size < m.body * 0.75 and span.origin_y < base(line) - 1.0


def regions_for(page, lines: list, images: list, m: Metrics) -> tuple[list, list]:
    """Surat ýerlerini tapýar; galan tekst setirlerini gaýtarýar."""
    regions: list = []
    # Fotosuratlar we PDF içindäki suratlar.
    for rect in images:
        regions.append(Region(kind=image_kind(page, rect), rect=list(rect)))
    # Bir hatardaky suratlary birleşdir.
    regions.sort(key=lambda r: r.rect[1])
    merged: list = []
    for r in regions:
        if merged and overlaps_y(merged[-1].rect, r.rect) and merged[-1].kind == r.kind:
            merged[-1].rect = union(merged[-1].rect, r.rect)
        else:
            merged.append(r)
    regions = merged

    text_lines = []
    for line in lines:
        host = next((r for r in regions if contains(r.rect, line.bbox, 2)), None)
        if host:
            host.lines.append(line)
            continue
        text_lines.append(line)

    # "Surat N" ýazgylaryny suratyň özüne goş.
    rest = []
    for line in text_lines:
        cap = re.fullmatch(r'\s*(Surat\s+\d+\s*)+', line.text, flags=re.I)
        host = next((r for r in regions if r.kind == 'photo' and -6 <= line.y0 - r.rect[3] < 30
                     and line.x0 >= r.rect[0] - 20 and line.x1 <= r.rect[2] + 20), None) if cap else None
        if host:
            host.rect = union(host.rect, line.bbox)
            host.lines.append(line)
        else:
            rest.append(line)
    text_lines = rest

    # Arapça setirler: yzygiderli setirler bir surat bolýar. Suratlar
    # sahypadaky ýerine görä tekst bilen bir hatara goýulýar.
    out_lines = []
    current: Region | None = None
    pictures = list(regions)
    stream = [(l.y0, 1, l) for l in text_lines] + [(r.rect[1], 0, r) for r in pictures]
    for _, kind, obj in sorted(stream, key=lambda t: (t[0], t[1])):
        if kind == 0:
            current = None
            out_lines.append(('region', obj))
            continue
        line = obj
        if line.arabic:
            if current is not None:
                current.rect = union(current.rect, line.bbox)
                current.lines.append(line)
            else:
                current = Region(kind='ink', rect=list(line.bbox), lines=[line])
                regions.append(current)
            out_lines.append(('region', current))
        else:
            current = None
            out_lines.append(('line', line))
    return out_lines, regions


def overlaps_y(a, b) -> bool:
    return min(a[3], b[3]) - max(a[1], b[1]) > 0


def union(a, b) -> list:
    return [min(a[0], b[0]), min(a[1], b[1]), max(a[2], b[2]), max(a[3], b[3])]


def contains(outer, inner, tol=0.0) -> bool:
    return (inner[0] >= outer[0] - tol and inner[1] >= outer[1] - tol
            and inner[2] <= outer[2] + tol and inner[3] <= outer[3] + tol)


def image_kind(page, rect) -> str:
    """Reňkli fotosurat ýa-da ak fonda gara ýazgy (garaňky temada reňklenýär)."""
    import pymupdf
    pix = page.get_pixmap(clip=pymupdf.Rect(rect), matrix=pymupdf.Matrix(0.5, 0.5))
    samples = pix.samples
    n = pix.n
    sat = light = 0
    total = pix.width * pix.height
    for i in range(0, len(samples), n * 7):
        r, g, b = samples[i], samples[i + 1], samples[i + 2]
        if max(r, g, b) - min(r, g, b) > 40:
            sat += 1
        if min(r, g, b) > 225:
            light += 1
    count = max(1, total // 7)
    return 'photo' if sat / count > 0.05 or light / count < 0.5 else 'ink'


# --------------------------------------------------------------------------
# Bloklar


def norm_space(text: str) -> str:
    return re.sub(r'\s+', ' ', text)


HYPHEN_LOG: list = []
TRANSLIT_RE = re.compile(r'\w:\w')
# Türkmen goşulmalarynyň başy: bular bilen başlanýan "söz" goşma sözüň bölegi däl.
SUFFIX_RE = re.compile(r'(lar|ler|lyk|lik|dyr|dir|dan|den|dyk|dik|syn|sin|sy|si|ny|ni|ly|li|ma|me|jak|jek|gy|gi|ky|ki|ça|çe|da|de|na|ne)')
_HYPHENATED: dict = {}


def HYPHENATED(vocab: set) -> list:
    key = id(vocab)
    if key not in _HYPHENATED:
        _HYPHENATED[key] = [w for w in vocab if '-' in w]
    return _HYPHENATED[key]


def join_hyphen(prev: str, nxt: str, vocab: set) -> tuple[str, int]:
    """Setir soňundaky defisi aýyrmalymy? Gaýtarýar (birleşdirilen, aýrylan defis sany).

    Defis saklanýar, eger: öňünde san bar ("27-nji"); defisli görnüş kitapda
    setir içinde duş gelýär ("ýa-da"); ýa-da arap sözleriniň transliterasiýasynda
    artikl ("minel-", "billä:hil-"). Beýleki ýagdaýlarda bogun bölüji hasaplanýar.
    """
    if prev.endswith('\xad'):
        # Ýumşak defis harp barlagyna girmeýär.
        return prev[:-1] + nxt.lstrip(), 0
    if not prev.endswith('-'):
        return prev + ' ' + nxt.lstrip() if prev and nxt else prev + nxt, 0
    head = re.search(r'([\w\'’:]+)-$', prev)
    tail = re.match(r'\s*([\w\'’:]+)', nxt)
    if not head or not tail:
        return prev + nxt.lstrip(), 0
    joined = (head.group(1) + tail.group(1)).lower()
    hyphened = (head.group(1) + '-' + tail.group(1)).lower()
    # Transliterasiýa: uzyn çekimli belgisi ":" söz içinde ("rahy:m").
    translit = bool(TRANSLIT_RE.search(prev[-30:]) or TRANSLIT_RE.search(nxt[:30]))
    head_w, tail_w = head.group(1).lower(), tail.group(1).lower()
    keep = head_w[-1].isdigit() or (joined not in vocab and (
        hyphened in vocab
        or any(w.startswith(hyphened) for w in HYPHENATED(vocab))
        # Arap sözlerini transliterasiýasynda artikl: "minel-", "wes-salä:h".
        or (translit and (head_w.endswith('l') or head_w[-1] == tail_w[0]))
        # Iki doly sözden düzülen goşma söz: "hezzet-hormat".
        or (len(head_w) >= 5 and len(tail_w) >= 5 and head_w in vocab and tail_w in vocab
            and not SUFFIX_RE.match(tail_w))
    ))
    HYPHEN_LOG.append((hyphened, 'keep' if keep else ('join' if joined in vocab else 'join?')))
    if keep:
        return prev + nxt.lstrip(), 0
    return prev[:-1] + nxt.lstrip(), 1


def line_spans(line: Line, m: Metrics) -> list:
    out = []
    for s in line.spans:
        if is_sup(s, line, m):
            out.append({'text': s.text.strip(), 'sup': True})
            continue
        item = {'text': s.text}
        if s.bold:
            item['bold'] = True
        if s.italic:
            item['italic'] = True
        out.append(item)
    return out


def merge_spans(spans: list) -> list:
    out: list = []
    for s in spans:
        if out and {k: v for k, v in out[-1].items() if k != 'text'} == {k: v for k, v in s.items() if k != 'text'}:
            out[-1]['text'] += s['text']
        else:
            out.append(dict(s))
    for s in out:
        s['text'] = norm_space(s['text'])
    # Boşluklary goňşy galyň böleklerden daşa çykar.
    cleaned = [s for s in out if s['text'] != '' ]
    if cleaned:
        cleaned[0]['text'] = cleaned[0]['text'].lstrip()
        cleaned[-1]['text'] = cleaned[-1]['text'].rstrip()
    return [s for s in cleaned if s['text'] != '']


class PageBuilder:
    def __init__(self, page, number, m: Metrics, vocab: set, book_id: str, out_dir: Path | None):
        self.page = page
        self.number = number
        self.m = m
        self.vocab = vocab
        self.book_id = book_id
        self.out_dir = out_dir
        self.blocks: list = []
        self.notes: list = []
        self.removed_hyphens = 0
        self.images: dict = {}
        self.page_lines: list = []

    # --- paragraf ýygnamak
    def _para(self, kind='paragraph', continues=False, align=None):
        block = {'type': kind, 'spans': [], 'continues': continues}
        if align:
            block['align'] = align
        self.blocks.append(block)
        return block

    def _append_line(self, block, line: Line):
        spans = line_spans(line, self.m)
        if not block['spans']:
            block['spans'] = spans
            return
        if block.get('lineBreaks'):
            block['spans'].append({'text': '\n'})
            block['spans'].extend(spans)
            return
        last = block['spans'][-1]
        # Soňky tekst bölegi bilen birleşdir (defis düzgüni).
        last_text = last['text'].rstrip(' ')
        first = spans[0]
        if (last_text.endswith('-') or last_text.endswith('\xad')) and not last.get('sup'):
            soft = last_text.endswith('\xad')
            joined, removed = join_hyphen(last_text, first['text'], self.vocab)
            self.removed_hyphens += removed
            removed = removed or soft
            if {k: v for k, v in last.items() if k != 'text'} == {k: v for k, v in first.items() if k != 'text'}:
                last['text'] = joined
                block['spans'].extend(spans[1:])
            else:
                cut = len(last_text) - (1 if removed else 0)
                last['text'] = last_text[:cut]
                block['spans'].extend(spans)
            return
        if last.get('sup'):
            block['spans'].append({'text': ' '})
        else:
            last['text'] = last['text'].rstrip(' ') + ' '
        block['spans'].extend(spans)

    def build(self, items: list, note_rows: list):
        m = self.m
        center = (m.left + m.right) / 2
        current = None
        last_kind = None
        heading = None
        for kind, obj in items:
            if kind == 'region':
                if self.blocks and self.blocks[-1].get('_region') is obj:
                    continue
                self.blocks.append({'type': 'image', '_region': obj})
                current = heading = None
                last_kind = 'region'
                continue
            line: Line = obj
            text = line.text.strip()
            size = line.main_size
            centered = abs((line.x0 + line.x1) / 2 - center) < 10 and line.x0 > m.left + 12
            big = size > m.body * 1.06
            short = line.x0 - m.left > m.indent + 8 and m.right - line.x1 > 15
            continues_heading = (
                heading is not None and last_kind == 'heading' and line.all_bold
                and heading['_size'] == round(size, 1) and line.y0 - heading['_y1'] < size * 0.9
                and (centered or heading['text'].endswith('-'))
            )
            body_heading = (
                centered and short and not text.startswith('«')
                and not text.endswith(('.', ',', ';', '-', '\xad'))
            )
            if line.all_bold and (big or body_heading or continues_heading):
                level_size = round(size, 1)
                if continues_heading:
                    joined, removed = join_hyphen(heading['text'].rstrip(), norm_space(text).strip(), self.vocab)
                    self.removed_hyphens += removed
                    heading['text'] = joined.strip()
                    heading['_y1'] = line.y1
                else:
                    heading = {'type': 'heading', 'text': norm_space(text).strip(), '_size': level_size, '_y1': line.y1}
                    self.blocks.append(heading)
                current = None
                last_kind = 'heading'
                continue
            heading = None
            offset = line.x0 - m.left
            if centered and offset > m.indent + 8 and line.x1 < m.right - 20:
                if current is None or current.get('align') != 'center' or last_kind != 'center':
                    current = self._para(continues=False, align='center')
                    current['lineBreaks'] = True
                self._append_line(current, line)
                last_kind = 'center'
                continue
            if offset > m.indent + 25:
                if current is None or last_kind != 'verse':
                    current = self._para(continues=False, align='verse')
                    current['lineBreaks'] = True
                self._append_line(current, line)
                last_kind = 'verse'
                continue
            starts = abs(offset - m.indent) <= 5 or offset > m.indent + 5
            if starts or current is None or last_kind not in ('para',):
                continues = not starts
                current = self._para(continues=continues)
            self._append_line(current, line)
            last_kind = 'para'

        # Dipnotlar: her hatar ýa tekst, ýa-da (arapça bolsa) surat.
        note = None
        for label, row in note_rows:
            if label is not None:
                note = {'label': label, 'blocks': []}
                self.notes.append(note)
            elif note is None:
                raise SourceError(f'sahypa {self.number}: belgisiz dipnot setiri')
            label_x1 = None
            if label is not None:
                label_x1 = row_label_span(row).bbox[2]
                row = without_label(row)
                if not row:
                    continue
            if any(l.arabic for l in row):
                rect = None
                for l in row:
                    for sp in l.spans:
                        if sp.text.strip() and (sp.arabic or sp.size > 3):
                            rect = list(sp.bbox) if rect is None else union(rect, sp.bbox)
                last = note['blocks'][-1] if note['blocks'] else None
                if last is not None and last['type'] == 'image':
                    # Köp setirli arapça dipnot bir surat bolýar.
                    last['_region'].rect = union(last['_region'].rect, rect)
                    last['_region'].lines.extend(row)
                else:
                    region = Region(kind='ink', rect=rect, lines=list(row), min_x=label_x1,
                                    min_y=note_rule_y(self.page, self.m))
                    note['blocks'].append({'type': 'image', '_region': region})
                continue
            line = Line([sp for l in row for sp in l.spans], row[0].bbox)
            last = note['blocks'][-1] if note['blocks'] else None
            if last is None or last['type'] != 'paragraph':
                last = {'type': 'paragraph', 'spans': [], 'continues': True}
                note['blocks'].append(last)
            self._append_line(last, line)

        # Arassala.
        out = []
        for block in self.blocks:
            if block['type'] == 'image':
                out.append(self._image(block['_region']))
            elif block['type'] == 'heading':
                out.append({'type': 'heading', 'text': block['text'], 'size': block['_size']})
            else:
                spans = merge_spans(block['spans'])
                if not spans:
                    continue
                b = {'type': 'paragraph', 'spans': spans, 'continues': block['continues']}
                if block.get('align'):
                    b['align'] = block['align']
                out.append(b)
        for note in self.notes:
            blocks = []
            for block in note['blocks']:
                if block['type'] == 'image':
                    blocks.append(self._image(block['_region'], note=note['label']))
                else:
                    spans = [{k: v for k, v in sp.items() if k != 'sup'} for sp in merge_spans(block['spans'])]
                    if spans:
                        blocks.append({'type': 'paragraph', 'spans': merge_spans(spans)})
            if not blocks:
                raise SourceError(f'sahypa {self.number}: boş dipnot {note["label"]}')
            note['blocks'] = blocks
        # Sahypadaky bellik belgileri bilen dipnotlar gabat gelmeli.
        refs = [s['text'] for b in out if b['type'] == 'paragraph' for s in b['spans'] if s.get('sup')]
        labels = [n['label'] for n in self.notes]
        if sorted(refs) != sorted(labels):
            raise SourceError(f'sahypa {self.number}: bellik belgileri {refs} dipnotlar {labels} bilen gabat gelmeýär')
        return out

    def _image(self, region: Region, note: str | None = None) -> dict:
        import pymupdf
        rect = pymupdf.Rect(region.rect)
        if region.kind == 'ink':
            pad_y = max(1.5 if note else 2.5, (rect.height / max(1, len(region.lines))) * 0.18)
            rect = pymupdf.Rect(rect.x0 - 3, rect.y0 - pad_y, rect.x1 + 3, rect.y1 + pad_y)
        rect = rect & self.page.rect
        if region.min_x is not None:
            rect.x0 = max(rect.x0, region.min_x + 0.5)
        if region.min_y is not None:
            rect.y0 = max(rect.y0, region.min_y + 1.0)
        # Goşmaça boşluk goňşy tekst setirine girmeli däl.
        own = {id(l) for l in region.lines}
        mid = (region.rect[1] + region.rect[3]) / 2
        for other in self.page_lines:
            if id(other) in own or other.x1 < rect.x0 or other.x0 > rect.x1:
                continue
            if (other.y0 + other.y1) / 2 > mid and other.y0 < rect.y1:
                rect.y1 = max(region.rect[3], other.y0 + 1.5)
            elif (other.y0 + other.y1) / 2 < mid and other.y1 > rect.y0:
                rect.y0 = min(region.rect[1], other.y1 - 1.5)
        index = len(self.images) + 1
        stem = f'p{self.number:03d}-n{note}-{index}' if note else f'p{self.number:03d}-{index}'
        name = f'{stem}.{"png" if region.kind == "ink" else "jpg"}'
        data = render_region(self.page, rect, region.kind)
        self.images[name] = data
        alt = ' '.join(norm_space(''.join(s.text for s in l.spans if not s.arabic)).strip()
                       for l in sorted(region.lines, key=lambda l: (l.y0, l.x0)))
        block = {
            'type': 'image',
            'asset': name,
            'kind': region.kind,
            'width': round(rect.width, 1),
            'height': round(rect.height, 1),
            'sha256': sha256_bytes(data),
        }
        alt = norm_space(alt).strip()
        if alt:
            block['alt'] = alt
        return block


def row_label_span(row: list):
    spans = sorted((sp for l in row for sp in l.spans if sp.text.strip()), key=lambda sp: sp.bbox[0])
    return spans[0] if spans else None


LABEL_RE = re.compile(r'^\s*(\d+)(?=\s|$)')


def row_label(row: list, refs: set) -> str | None:
    """Dipnot hataryndaky çep belgi: tekstde ýokary belgi hökmünde bar bolan san."""
    first = row_label_span(row)
    if first is None or first.arabic:
        return None
    match = LABEL_RE.match(first.text)
    return match.group(1) if match and match.group(1) in refs else None


def without_label(row: list) -> list:
    """Belgini hatardan aýyrýar (aýry bölek ýa-da tekstiň başy)."""
    first = row_label_span(row)
    out = []
    for line in row:
        spans = []
        for sp in line.spans:
            if sp is first:
                rest = LABEL_RE.sub('', sp.text, count=1)
                if not rest.strip():
                    continue
                sp = Span(rest, sp.font, sp.size, sp.bold, sp.italic, sp.bbox, sp.origin_y)
            spans.append(sp)
        if any(sp.text.strip() for sp in spans):
            out.append(Line(spans, line.bbox))
    return out


def is_small(line: Line, m: Metrics) -> bool:
    if not any(ch.isalnum() for ch in line.text):
        return True  # diňe nokat/boşluk
    if line.arabic:
        return max(sp.size for sp in line.spans if sp.arabic) < m.body * 1.1
    return line.main_size < m.body * 0.8


def note_rule_y(page, m: Metrics) -> float | None:
    """Dipnotlaryň üstündäki gysga keseleýin çyzyk (bar bolsa)."""
    best = None
    for drawing in page.get_drawings():
        r = drawing['rect']
        if r.height < 1.5 and 25 < r.width < 200 and abs(r.x0 - m.left) < 30 and r.y0 > page.rect.height * 0.35:
            best = r.y0 if best is None else max(best, r.y0)
    return best


def split_notes(page, lines: list, m: Metrics) -> tuple[list, list]:
    """Sahypanyň aşagyndaky dipnot zolagyny bölüp aýyrýar."""
    refs = {sp.text.strip() for l in lines for sp in l.spans if is_sup(sp, l, m)}
    ordered = sorted(lines, key=lambda l: (l.y0, l.x0))
    rule = note_rule_y(page, m) if refs else None
    if rule is not None:
        zone = [l for l in ordered if (l.y0 + l.y1) / 2 > rule]
    else:
        cut = len(ordered)
        while cut > 0 and is_small(ordered[cut - 1], m):
            cut -= 1
        zone = ordered[cut:]
    # Hatarlar: bir esasy çyzykdaky setirler.
    rows: list = []
    for line in sorted(zone, key=lambda l: base(l)):
        if rows and abs(base(rows[-1][-1]) - base(line)) < 5:
            rows[-1].append(line)
        else:
            rows.append([line])
    # Zolak belgili hatardan başlamaly; başlamasa, ol dipnot däl.
    while rows and row_label(rows[0], refs) is None:
        rows.pop(0)
    if not rows:
        return lines, []
    zone_ids = {id(l) for row in rows for l in row}
    body = [l for l in lines if id(l) not in zone_ids]
    return body, [(row_label(row, refs), sorted(row, key=lambda l: l.x0)) for row in rows]


def render_region(page, rect, kind: str) -> bytes:
    import pymupdf
    from PIL import Image

    zoom = INK_ZOOM if kind == 'ink' else PHOTO_ZOOM
    pix = page.get_pixmap(clip=rect, matrix=pymupdf.Matrix(zoom, zoom), colorspace=pymupdf.csGRAY if kind == 'ink' else pymupdf.csRGB, alpha=False)
    mode = 'L' if kind == 'ink' else 'RGB'
    img = Image.frombytes(mode, (pix.width, pix.height), pix.samples)
    buf = io.BytesIO()
    if kind == 'ink':
        # Ýazgy = alfa kanaly; reňki programma temadan berýär.
        alpha = img.point(lambda v: 0 if v > 238 else min(255, round((255 - v) * 1.08)))
        alpha = alpha.quantize(colors=16).convert('L')
        black = Image.new('L', img.size, 0)
        Image.merge('LA', (black, alpha)).save(buf, 'PNG', optimize=True)
    else:
        img.save(buf, 'JPEG', quality=82, optimize=True, progressive=True)
    return buf.getvalue()


# --------------------------------------------------------------------------
# Mazmun


FUZZY_LOG: list = []
TOC_LINE = re.compile(r'^(?P<title>.*?)[\s.…]*\.{3,}[\s.…]*(?P<page>\d+)?\s*$')


def key(text: str) -> str:
    return ''.join(ch for ch in text.casefold() if ch.isalnum())


def printed_toc(doc, book: dict, extracted: list) -> list:
    """Kitabyň öz "Mazmuny" sahypalaryndaky setirler (ady, basylan sahypasy)."""
    entries = []
    pending = ''
    for number in book['tocPages']:
        page = doc[number - 1]
        for line in sorted(extracted[number - 1][0], key=lambda l: (l.y0, l.x0)):
            text = norm_space(line.text).strip()
            if not text or is_page_number(line, page, number) or key(text) == 'mazmuny':
                continue
            match = TOC_LINE.match(text)
            if not match:
                pending = (pending + ' ' + text).strip()
                continue
            title = (pending + ' ' + match.group('title')).strip().rstrip('.').strip()
            pending = ''
            printed = int(match.group('page')) if match.group('page') else None
            entries.append((title, printed))
    if pending:
        raise SourceError(f'mazmun setiri gutarmady: {pending!r}')
    return entries


def page_keys(page: dict) -> tuple[list, str]:
    heads = [key(b['text']) for b in page['blocks'] if b['type'] == 'heading']
    body = ''.join(key(''.join(s['text'] for s in b['spans'])) for b in page['blocks'] if b['type'] == 'paragraph')
    return heads, ''.join(heads) + body


def build_toc(pages: list, entries: list, aliases: dict, omit: list = (), levels: str = 'flat') -> list:
    """Basylan mazmuny kitapdaky sahypalara baglaýar (fail-closed)."""
    index = {p['number']: page_keys(p) for p in pages}
    pages_by_number = {p['number']: p for p in pages}
    numbers = [p['number'] for p in pages]
    toc = []
    missing = []
    cursor = numbers[0]
    for title, printed in entries:
        if title in omit:
            continue
        k = key(aliases.get(title, title))

        def heading_hit(n):
            heads, _ = index[n]
            return any(k in h or (len(h) >= max(6, len(k) * 0.6) and h in k) for h in heads)

        def text_hit(n):
            return k in index[n][1]

        found = None
        if printed is not None:
            near = sorted((n for n in numbers if abs(n - printed) <= 3), key=lambda n: abs(n - printed))
            found = next((n for n in near if heading_hit(n)), None) or next((n for n in near if text_hit(n)), None)
        else:
            # Mazmunyň tertibi kitapdan azajyk tapawutlanyp biler, şonuň
            # üçin öňde tapylmasa, tutuş kitapda gözlenýär.
            ahead = [n for n in numbers if n >= cursor] + [n for n in numbers if n < cursor]
            found = next((n for n in ahead if heading_hit(n)), None) or next((n for n in ahead if text_hit(n)), None)
        if found is None:
            # Mazmundaky ady sözbaşydan azajyk tapawutly bolup biler
            # ("Öleniňden" / "ÖLÜMDEN"): ýakyndaky sözbaşylar bilen meňzeşlik.
            import difflib
            window = [n for n in numbers if cursor <= n <= cursor + 6] if printed is None else \
                [n for n in numbers if abs(n - printed) <= 3]
            scored = [(difflib.SequenceMatcher(None, k, h).ratio(), n, h) for n in window for h in index[n][0]]
            best = max(scored, default=None)
            if best and best[0] >= 0.75:
                found = best[1]
                FUZZY_LOG.append((title, best[2], round(best[0], 2), found))
        if found is None:
            missing.append(f'{title!r} ({printed}, {cursor}-den soň)')
            continue
        cursor = max(cursor, found)
        entry = {'title': title, 'page': found, '_style': entry_style(pages_by_number[found], k)}
        if printed is not None and printed != found:
            entry['printedPage'] = printed
        toc.append(entry)
    if missing:
        raise SourceError('mazmun setirleri kitapda tapylmady: ' + '; '.join(missing))
    if levels == 'flat':
        for e in toc:
            e.pop('_style')
            e['level'] = 0
        return toc
    return assign_levels(toc)


PART_RE = re.compile(r'^[IVX]+ BÖLÜM$')
NUMBERED_RE = re.compile(r'^\d+\.\s')


def entry_style(page: dict, k: str) -> dict:
    """Mazmun setiriniň kitapdaky sözbaşysynyň görnüşi (ölçeg, baş harplar)."""
    import difflib
    best = None
    for index, block in enumerate(page['blocks']):
        if block['type'] == 'heading':
            text, size = block['text'], block['size']
        elif block['type'] == 'paragraph':
            text, size = ''.join(s['text'] for s in block['spans']), None
            if k not in key(text)[:len(k) + 25]:
                continue
        else:
            continue
        hk = key(text)
        score = 1.0 if k in hk else difflib.SequenceMatcher(None, k, hk).ratio()
        if block['type'] == 'paragraph':
            score -= 0.2
        if best is None or score > best[0]:
            best = (score, index, text, size)
    if best is None:
        raise SourceError(f'mazmun setiriniň sözbaşysy tapylmady: {k}')
    _, index, text, size = best
    # Ýaýyň içi ("(Namazy bozmaýan zatlar)") baş harp barlagyna girmeýär.
    letters = [ch for ch in text.split('(')[0] if ch.isalpha()]
    return {'block': index, 'size': size, 'upper': bool(letters) and all(ch.isupper() for ch in letters)}


def assign_levels(toc: list) -> list:
    """Kitabyň öz sözbaşy görnüşlerinden derejeler (0-3).

    Basylan mazmunda girim ýok, emma kitabyň içinde sözbaşylaryň görnüşi
    yzygiderli: "I BÖLÜM" -> BAŞ HARPLY sözbaşylar -> adaty sözbaşylar ->
    kiçi ölçegli (<= 14.5 pt) adaty sözbaşylar. Bölümiň öz ady (meselem
    "Iman-ynanç esaslary") şol sözbaşy blogynda bolsa, bölüme `subtitle`
    bolup goşulýar. Mazmunyň tertibi we atlary üýtgemeýär.
    """
    out: list = []
    has_parts = any(PART_RE.match(e['title']) for e in toc)
    have_l2 = False
    for e in toc:
        style = e.pop('_style')
        prev = out[-1] if out else None
        if PART_RE.match(e['title']):
            level = 0
            have_l2 = False
            e['_partBlock'] = (e['page'], style['block'])
        elif (prev is not None and prev.get('_partBlock') == (e['page'], style['block'])
              and not NUMBERED_RE.match(e['title']) and 'subtitle' not in prev):
            prev['subtitle'] = e['title']
            continue
        elif style['upper']:
            level = 1
            have_l2 = False
        elif style['size'] is not None and style['size'] <= 14.5 and have_l2:
            level = 3
        else:
            level = 2
            have_l2 = True
        e['level'] = level
        out.append(e)
    for e in out:
        e.pop('_partBlock', None)
    if not has_parts:
        # Kitapda bölüm ýok: iň ýokary dereje 0 bolsun.
        top = min(e['level'] for e in out)
        for e in out:
            e['level'] -= top
    # Derejeler birden köp bökmeli däl.
    previous = -1
    for e in out:
        if e['level'] > previous + 1:
            raise SourceError(f'mazmun derejesi bökýär: {e["title"]!r}')
        previous = e['level']
    return out


# --------------------------------------------------------------------------
# Barlag


def letters(text: str) -> collections.Counter:
    return collections.Counter(ch for ch in text if not ch.isspace() and ch != '\xad')


def source_letters(lines: list) -> collections.Counter:
    c = collections.Counter()
    for l in lines:
        for s in l.spans:
            if s.arabic:
                continue
            c.update(letters(s.text))
    return c


def output_letters(page: dict) -> collections.Counter:
    c = collections.Counter()
    for b in page['blocks']:
        if b['type'] == 'heading':
            c.update(letters(b['text']))
        elif b['type'] == 'paragraph':
            for s in b['spans']:
                c.update(letters(s['text']))
        elif b['type'] == 'image':
            c.update(letters(b.get('alt', '')))
    for n in page['notes']:
        c.update(letters(n['label']))
        for b in n['blocks']:
            if b['type'] == 'image':
                c.update(letters(b.get('alt', '')))
            else:
                for s in b['spans']:
                    c.update(letters(s['text']))
    return c


# --------------------------------------------------------------------------


def build(book_id: str, source_dir: Path, write_images: bool = True) -> tuple[dict, dict]:
    import pymupdf

    if book_id not in BOOKS:
        raise SourceError(f'näbelli kitap: {book_id}')
    book = BOOKS[book_id]
    path = source_dir / book['file']
    data = path.read_bytes()
    digest = sha256_bytes(data)
    if digest != book['sha256']:
        raise SourceError(f'{path}: SHA-256 gabat gelmeýär ({digest})')
    doc = pymupdf.open(stream=data, filetype='pdf')
    fix = case_fix_table(doc, book['caseFixReference']) if book['caseFixFonts'] else {}
    fix.update(book.get('glyphOverrides', {}))

    extracted = []
    for page in doc:
        extracted.append(extract_lines(page, book, fix))
    # Täk we jübüt sahypalaryň gyralary tapawutly.
    metrics = {parity: book_metrics([lines for i, (lines, _) in enumerate(extracted) if (i + 1) % 2 == parity])
               for parity in (0, 1)}

    # Sözlük diňe setir içindäki doly sözlerden: setiriň ilkinji sözi we
    # defis bilen gutarýan soňky sözi bölek bolup biler.
    vocab = set()
    for lines, _ in extracted:
        for l in lines:
            text = l.text.strip()
            words = re.findall(r"[\w'’:]+(?:-[\w'’:]+)*-?", text)
            for w in words[1:]:
                if w.endswith('-') or text.endswith(('\xad',)) and w is words[-1]:
                    continue
                vocab.add(w.lower())
                vocab.update(part for part in w.lower().split('-') if part)

    pages = []
    blank: list = []
    images: dict = {}
    for index, (page, (lines, imgs)) in enumerate(zip(doc, extracted)):
        number = index + 1
        if number in book['tocPages']:
            continue
        kept = [l for l in lines if not is_page_number(l, page, number)]
        dropped_number = len(kept) != len(lines)
        m = metrics[number % 2]
        m.plain_sup = number in book.get('plainSupPages', [])
        body, note_rows = split_notes(page, kept, m)
        items, _ = regions_for(page, body, imgs, m)
        builder = PageBuilder(page, number, m, vocab, book_id, None)
        builder.page_lines = kept
        blocks = builder.build(items, note_rows)
        if not blocks:
            # Boş sahypa (diňe sahypa belgisi): aç-açan hasaba alynýar.
            if any(l.text.strip() for l in kept) or imgs:
                raise SourceError(f'sahypa {number}: mazmun bar, emma blok ýok')
            blank.append(number)
            continue
        out = {'number': number, 'blocks': blocks, 'notes': builder.notes}
        src = source_letters(kept)
        got = output_letters(out)
        hyph = collections.Counter({'-': builder.removed_hyphens})
        if got + hyph != src:
            missing = src - got - hyph
            extra = got + hyph - src
            raise SourceError(f'sahypa {number}: harp barlagy şowsuz; ýok={dict(missing)} artyk={dict(extra)}')
        images.update({f'{name}': blob for name, blob in builder.images.items()})
        out['printed'] = dropped_number
        pages.append(out)

    for p in pages:
        if not p.pop('printed'):
            p['unnumbered'] = True

    result = {
        'schema': SCHEMA,
        'id': book_id,
        'title': book['title'],
        'author': book['author'],
        'publisher': book['publisher'],
        'year': book['year'],
        'language': 'tk',
        'source': {
            'file': book['file'],
            'sha256': digest,
            'pdfPages': doc.page_count,
            'tool': f'pymupdf {pymupdf.__version__}',
        },
        'skippedPages': {'contents': book['tocPages'], 'blank': blank},
        'bodySize': metrics[1].body,
        'pageCount': len(pages),
        'toc': build_toc(pages, printed_toc(doc, book, extracted), book.get('tocAliases', {}),
                         book.get('tocOmit', []), book['tocLevels']),
        'pages': pages,
    }
    if not result['toc']:
        raise SourceError('mazmun boş')
    return result, images


def encode(book: dict) -> str:
    return json.dumps(book, ensure_ascii=False, separators=(',', ':')) + '\n'


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument('book', choices=sorted(BOOKS))
    parser.add_argument('--check', action='store_true', help='diňe deňeşdir, ýazma')
    parser.add_argument('--source', type=Path, default=Path(os.environ.get('KITAP_SOURCE_DIR', DEFAULT_SOURCE)))
    args = parser.parse_args()
    try:
        book, images = build(args.book, args.source)
        if os.environ.get('KITAP_HYPHEN_REPORT'):
            for word, decision in HYPHEN_LOG:
                print(decision, word, file=sys.stderr)
        for item in FUZZY_LOG:
            print('mazmun meňzeşlik boýunça:', *item, file=sys.stderr)
    except (SourceError, OSError) as error:
        print(f'ÝALŇYŞLYK: {error}', file=sys.stderr)
        return 1
    folder = OUT_DIR / args.book
    target = folder / 'book.json'
    text = encode(book)
    if args.check:
        ok = target.exists() and target.read_text(encoding='utf-8') == text
        for name, blob in images.items():
            f = folder / name
            ok = ok and f.exists() and f.read_bytes() == blob
        expected = set(images) | {'book.json'}
        ok = ok and {p.name for p in folder.iterdir()} == expected
        print('gabat gelýär' if ok else 'TAPAWUT BAR', file=sys.stderr)
        return 0 if ok else 1
    folder.mkdir(parents=True, exist_ok=True)
    for old in folder.iterdir():
        if old.name != 'book.json' and old.name not in images:
            old.unlink()
    for name, blob in images.items():
        (folder / name).write_bytes(blob)
    target.write_text(text, encoding='utf-8')
    size = sum(len(b) for b in images.values()) + len(text.encode())
    print(f'{target.relative_to(ROOT)}: {book["pageCount"]} sahypa, {len(images)} surat, '
          f'{len(book["toc"])} mazmun setiri, {size / 1e6:.1f} MB')
    return 0


if __name__ == '__main__':
    sys.exit(main())
