#!/usr/bin/env python3
"""Synthesizes the placeholder prayer-time notification sounds (stdlib only).

These are original, generated tones (no third-party recordings) until the
owner supplies the final sounds. Writes the same WAV twice: Android raw
resources (notification channels) and Flutter assets (in-app preview).

    python3 tools/sounds/make_notification_sounds.py
"""

import math
import struct
import wave
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
RATE = 22050


def bell(freq, start, length, gain=0.6, decay=3.0):
    """A soft bell: fundamental plus inharmonic partials, exponential decay."""
    partials = [(1.0, 1.0), (2.0, 0.35), (2.76, 0.18), (5.4, 0.06)]
    out = []
    for i in range(int(length * RATE)):
        t = i / RATE
        env = math.exp(-decay * t) * min(1.0, t / 0.008)
        s = sum(a * math.sin(2 * math.pi * freq * m * t) for m, a in partials)
        out.append((start + i, gain * env * s / 1.6))
    return out


SOUNDS = {
    # name: (total seconds, [(freq Hz, start s, length s, gain, decay)])
    1: (2.2, [(880, 0.0, 2.2, 0.7, 2.6)]),
    2: (2.6, [(1318.5, 0.0, 1.4, 0.6, 3.2), (1046.5, 0.45, 2.15, 0.6, 2.4)]),
    3: (2.4, [(659.3, 0.0, 1.2, 0.5, 4.0), (784.0, 0.3, 1.2, 0.5, 4.0),
              (987.8, 0.6, 1.8, 0.6, 2.8)]),
    4: (1.8, [(1760, 0.0, 1.8, 0.45, 3.5), (2637, 0.12, 1.6, 0.25, 4.5)]),
    5: (4.0, [(523.3, 0.0, 4.0, 0.7, 1.1), (784.0, 0.0, 4.0, 0.25, 1.4)]),
}


def render(total, notes):
    buf = [0.0] * int(total * RATE)
    for freq, start, length, gain, decay in notes:
        for idx, v in bell(freq, int(start * RATE), length, gain, decay):
            if idx < len(buf):
                buf[idx] += v
    peak = max(abs(v) for v in buf) or 1.0
    fade = int(0.05 * RATE)  # no click at the end
    for k in range(fade):
        buf[-1 - k] *= k / fade
    return [v / peak * 0.85 for v in buf]


def write(path, samples):
    path.parent.mkdir(parents=True, exist_ok=True)
    with wave.open(str(path), 'wb') as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(b''.join(struct.pack('<h', int(v * 32767)) for v in samples))


def main():
    for n, (total, notes) in SOUNDS.items():
        samples = render(total, notes)
        for folder in ('android/app/src/main/res/raw', 'assets/sounds'):
            write(ROOT / folder / f'wagt_ses_{n}.wav', samples)
        print(f'wagt_ses_{n}.wav  {total:.1f} s')


if __name__ == '__main__':
    main()
