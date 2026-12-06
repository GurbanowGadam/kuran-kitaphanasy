#!/usr/bin/env python3
"""Checks the Play Store texts in docs/play-store/STORE_LISTING_*.md against
Google Play's limits: title 30, short description 80, full description 4000,
release notes 500 characters (Unicode code points, as Play counts them).

    python3 tools/release/check_store_texts.py
"""

import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
LIMITS = [
    ('Uygulama adı', 30),
    ('Kısa açıklama', 80),
    ('Tam açıklama', 4000),
    ('Sürüm notu', 500),
]


def blocks(text):
    """Heading → content of the first ```text block under it."""
    out = {}
    for m in re.finditer(r'^## (.+?)\n(.*?)(?=^## |\Z)', text, re.M | re.S):
        code = re.search(r'```text\n(.*?)\n```', m.group(2), re.S)
        if code:
            out[m.group(1)] = code.group(1)
    return out


def main():
    failed = False
    for path in sorted((ROOT / 'docs/play-store').glob('STORE_LISTING_*.md')):
        found = blocks(path.read_text(encoding='utf-8'))
        for label, limit in LIMITS:
            text = next((v for k, v in found.items() if k.startswith(label)), None)
            if text is None:
                print(f'FAIL {path.name}: "{label}" bölümü yok')
                failed = True
                continue
            n = len(text)
            ok = n <= limit
            failed |= not ok
            print(f'{"ok  " if ok else "FAIL"} {path.name}: {label} {n}/{limit}')
        for k, v in found.items():
            if re.search(r'hadis|hadys', v, re.I) and 'kaldırıldı' not in v \
                    and 'aýryldy' not in v:
                print(f'FAIL {path.name}: "{k}" kaldırılan hadis bölümünden bahsediyor')
                failed = True
    sys.exit(1 if failed else 0)


if __name__ == '__main__':
    main()
