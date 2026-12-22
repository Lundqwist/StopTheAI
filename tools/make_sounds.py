"""Generates the game's sound effects as WAV files (original, no third-party audio).

Run with:  python tools/make_sounds.py [output folder]   (default: assets/sounds)
"""
import math
import os
import random
import struct
import sys
import wave

RATE = 22050


def write(path, samples):
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(b"".join(struct.pack("<h", int(max(-1.0, min(1.0, s)) * 32000)) for s in samples))


def tone(duration, f_start, f_end, decay, wave_type="sine"):
    out = []
    phase = 0.0
    n = int(duration * RATE)
    for i in range(n):
        t = i / n
        phase += 2 * math.pi * (f_start + (f_end - f_start) * t) / RATE
        v = math.sin(phase)
        if wave_type == "square":
            v = 1.0 if v >= 0 else -1.0
        out.append(v * math.exp(-decay * t))
    return out


def noise(rng, duration, decay):
    n = int(duration * RATE)
    return [(rng.random() * 2 - 1) * math.exp(-decay * i / n) for i in range(n)]


def mix(*tracks):
    """Adds (samples, gain) tracks together."""
    n = max(len(t) for t, _ in tracks)
    return [sum((t[i] if i < len(t) else 0.0) * g for t, g in tracks) for i in range(n)]


def main():
    out = sys.argv[1] if len(sys.argv) > 1 else "assets/sounds"
    os.makedirs(out, exist_ok=True)
    rng = random.Random(7)
    write(os.path.join(out, "shoot.wav"), mix((noise(rng, 0.15, 7), 0.5), (tone(0.15, 140, 55, 6), 0.7)))
    write(os.path.join(out, "hit.wav"), mix((noise(rng, 0.2, 9), 0.4), (tone(0.2, 220, 70, 7), 0.8)))
    write(os.path.join(out, "fall.wav"), mix((tone(0.7, 620, 90, 3), 0.7)))
    write(os.path.join(out, "cross.wav"), mix((tone(0.45, 110, 100, 3.5, "square"), 0.35), (tone(0.45, 104, 96, 3.5, "square"), 0.35)))
    write(os.path.join(out, "place.wav"), mix((tone(0.08, 900, 600, 6), 0.7)))
    print("wrote sounds to", out)


main()
