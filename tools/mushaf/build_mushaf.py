#!/usr/bin/env python3
"""Mushaf sahypalaryny sahybyň Arapça PDF-inden surat edip taýýarlaýar.

Çeşme: assets/data/pages.json `source.path` (sahybyň PDF-i, git-e girmeýär),
SHA-256 bilen barlanýar. Her okalýan sahypa (`pdfPage`) PDF-iň özünden
üýtgedilmän çyzylýar (pdftoppm), diňe 16 reňke çenli azaldylýar we ýitgisiz
WebP bolup ýazylýar. Palitra: sahypanyň 15 esasy reňki (MEDIANCUT) + çapdaky
takyk gyzyl (223, 28, 64), şeýdip «Allah» lafzy we wakf belgileri gülgüne
öwrülmeýär. Tekst täzeden ýazylmaýar, kesilmeýär, çaklanmaýar.

Önüm: assets/mushaf/pages/pNNN.webp (NNN = PDF sahypasy) we
assets/mushaf/manifest.json (her faýlyň SHA-256-sy).

Ulanyş:
  python3 tools/mushaf/build_mushaf.py           # gur (pdftoppm, Pillow gerek)
  python3 tools/mushaf/build_mushaf.py --check   # diňe manifest bilen deňeşdir
"""
from __future__ import annotations

import argparse
import hashlib
import io
import json
import os
import subprocess
import sys
import tempfile
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
PAGES = ROOT / 'assets/data/pages.json'
OUT = ROOT / 'assets/mushaf'
DPI = 140  # 1048 × 1516 px: telefon ekranynyň giňligine ýakyn
COLORS = 16
PRINT_RED = (223, 28, 64)  # PDF-däki gyzyl (Allah lafzy, wakf belgileri)


def sha256(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def reduce_colours(image):
    """Reňkleri COLORS-a çenli azalt; çap gyzylyny hökman sakla."""
    from PIL import Image

    base = image.quantize(COLORS - 1, method=Image.Quantize.MEDIANCUT,
                          dither=Image.Dither.NONE).convert('RGB')
    palette = [colour for _, colour in base.getcolors(1 << 24)]
    palette.append(PRINT_RED)
    flat = [value for colour in palette for value in colour]
    holder = Image.new('P', (1, 1))
    holder.putpalette(flat + flat[:3] * (256 - len(palette)))
    return image.quantize(palette=holder,
                          dither=Image.Dither.NONE).convert('RGB')


def render(args: tuple[str, int]) -> tuple[int, bytes, int, int]:
    from PIL import Image

    pdf, page = args
    with tempfile.TemporaryDirectory() as tmp:
        base = os.path.join(tmp, 'p')
        subprocess.run(
            ['pdftoppm', '-f', str(page), '-l', str(page), '-r', str(DPI),
             '-singlefile', '-png', pdf, base],
            check=True,
        )
        image = Image.open(base + '.png').convert('RGB')
    small = reduce_colours(image)
    buffer = io.BytesIO()
    small.save(buffer, 'WEBP', lossless=True, quality=100, method=6)
    return page, buffer.getvalue(), small.width, small.height


def source() -> tuple[dict, list[int]]:
    doc = json.loads(PAGES.read_text(encoding='utf-8'))
    pages = [item['pdfPage'] for item in doc['items']]
    if any(not isinstance(p, int) for p in pages) or len(set(pages)) != len(pages):
        sys.exit('pages.json: pdfPage ýok ýa-da gaýtalanýar')
    return doc['source'], pages


def build() -> None:
    src, pages = source()
    pdf = os.path.expanduser(src['path'])
    if not os.path.exists(pdf):
        sys.exit(f'Çeşme PDF tapylmady: {pdf}')
    if sha256(Path(pdf).read_bytes()) != src['sha256']:
        sys.exit('Çeşme PDF-iň SHA-256-sy pages.json bilen gabat gelmeýär')
    (OUT / 'pages').mkdir(parents=True, exist_ok=True)
    entries = []
    with ProcessPoolExecutor() as pool:
        for page, data, width, height in pool.map(
            render, [(pdf, p) for p in pages], chunksize=8
        ):
            name = f'p{page:03d}.webp'
            (OUT / 'pages' / name).write_bytes(data)
            entries.append({'pdfPage': page, 'file': f'pages/{name}',
                            'width': width, 'height': height,
                            'sha256': sha256(data)})
    manifest = {
        'source': {'path': src['path'], 'sha256': src['sha256'],
                   'renderer': 'pdftoppm', 'dpi': DPI,
                   'colors': COLORS, 'printRed': list(PRINT_RED),
                   'format': 'webp-lossless'},
        'pages': entries,
    }
    (OUT / 'manifest.json').write_text(
        json.dumps(manifest, ensure_ascii=False, indent=1) + '\n',
        encoding='utf-8')
    total = sum((OUT / e['file']).stat().st_size for e in entries)
    print(f'{len(entries)} sahypa, {total / 1e6:.1f} MB')


def check() -> None:
    _, pages = source()
    manifest = json.loads((OUT / 'manifest.json').read_text(encoding='utf-8'))
    listed = [e['pdfPage'] for e in manifest['pages']]
    if listed != pages:
        sys.exit('manifest sahypalary pages.json bilen gabat gelmeýär')
    bad = [e['file'] for e in manifest['pages']
           if not (OUT / e['file']).exists()
           or sha256((OUT / e['file']).read_bytes()) != e['sha256']]
    if bad:
        sys.exit(f'{len(bad)} surat ýok ýa-da üýtgedilen: {bad[:5]}')
    print(f'gabat gelýär: {len(listed)} sahypa')


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('--check', action='store_true')
    (check if parser.parse_args().check else build)()
