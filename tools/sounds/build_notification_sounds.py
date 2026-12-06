#!/usr/bin/env python3
"""Builds the prayer-time notification sounds from the owner's chosen sources.

Sources live outside git in ~/kuran-kitaphanasy-kaynak/sesler/ (or --source)
and are checked against the SHA-256 below before anything is written. Each is
trimmed (leading silence, at most 5 s, soft fade-out), loudness-normalized and
written as 22.05 kHz mono 16-bit WAV twice: Android raw resources
(notification channels) and Flutter assets (in-app preview). Needs ffmpeg.

    python3 tools/sounds/build_notification_sounds.py

Changing a sound also requires raising VERSION together with alertSoundVersion
in lib/prayer_times/alerts/prayer_alerts.dart and the folder in pubspec.yaml.
"""

import argparse
import hashlib
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
DEFAULT_SOURCE = Path.home() / 'kuran-kitaphanasy-kaynak' / 'sesler'
# Must equal alertSoundVersion in lib/prayer_times/alerts/prayer_alerts.dart
# (and pubspec.yaml's assets/sounds/vN/): the preview folder and the Android
# channel ids change with it, because both keep a copy of the old sounds.
VERSION = 2

# (output number, source file, sha256, origin) — owner's choice 2026-12-06.
SOUNDS = [
    (1, 'ses_1.mp3',
     '163bc7a0c06142ca5393f906ffbc07fbb598fad36edf8cdb7832417ced9b6848',
     'Sahibin verdiği ses (ses_1.mp3)'),
    (2, 'freesound_563312_harp-motif1.mp3',
     '730aae43877521b14a965bc5b87e00ce4519522dc87f4b0f4a371b15e38efca9',
     'freesound.org/s/563312 "harp-motif1" (DaVince21), CC0 1.0'),
    (3, 'freesound_563355_celesta-chime.mp3',
     '27382f4b40c7f5a38c8db4a668d5f730152612bd82e158c29baf5f7558ec4599',
     'freesound.org/s/563355 "Celesta Chime" (nicholasdaryl), CC0 1.0'),
]

FILTER = (
    'silenceremove=start_periods=1:start_threshold=-50dB,'
    'atrim=0:5,afade=t=out:st=4.2:d=0.8,'
    'loudnorm=I=-16:TP=-1.5:LRA=11'
)


def sha256(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def main():
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument('--source', type=Path, default=DEFAULT_SOURCE)
    args = parser.parse_args()
    for _, name, digest, _ in SOUNDS:
        path = args.source / name
        if not path.is_file() or sha256(path) != digest:
            sys.exit(f'missing or changed source: {path}')
    folders = [ROOT / 'android/app/src/main/res/raw',
               ROOT / f'assets/sounds/v{VERSION}']
    for old in [*folders[0].glob('wagt_ses_*.wav'),
                *(ROOT / 'assets/sounds').rglob('wagt_ses_*.wav')]:
        old.unlink()
    folders[1].mkdir(parents=True, exist_ok=True)
    for n, name, _, origin in SOUNDS:
        for folder in folders:
            out = folder / f'wagt_ses_{n}.wav'
            subprocess.run(
                ['ffmpeg', '-hide_banner', '-loglevel', 'error', '-y',
                 '-i', str(args.source / name), '-af', FILTER,
                 '-ar', '22050', '-ac', '1', '-c:a', 'pcm_s16le', str(out)],
                check=True,
            )
        print(f'wagt_ses_{n}.wav  ← {origin}')


if __name__ == '__main__':
    main()
