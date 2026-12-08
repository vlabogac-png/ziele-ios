#!/usr/bin/env python3
"""Generates the check-off sounds (spec 2026-10-16 §7) with plain sine/noise synthesis.

    python3 scripts/make-sounds.py

Writes App/Resources/Sounds/check.caf (soft click, < 150 ms) and done.caf (short
two-tone chord). Needs only the Python standard library and macOS `afconvert`.
"""
import math
import os
import random
import struct
import subprocess
import tempfile
import wave

RATE = 44100
OUT = os.path.join(os.path.dirname(__file__), "..", "App", "Resources", "Sounds")


def tone(freq, start, length, decay, gain):
    """A sine partial starting at `start` seconds with an exponential decay."""
    def sample(t):
        local = t - start
        if local < 0 or local > length:
            return 0.0
        attack = min(1.0, local / 0.003)  # 3 ms, no click from a hard edge
        return gain * attack * math.exp(-local / decay) * math.sin(2 * math.pi * freq * local)
    return sample


def render(name, duration, partials, noise=0.0):
    random.seed(7)  # same bytes on every run
    frames = bytearray()
    for i in range(int(RATE * duration)):
        t = i / RATE
        value = sum(p(t) for p in partials)
        if noise and t < 0.004:  # tiny transient makes the click feel tactile
            value += noise * (1 - t / 0.004) * random.uniform(-1, 1)
        # fade the last 10 ms to silence
        value *= min(1.0, (duration - t) / 0.01)
        frames += struct.pack("<h", int(max(-1.0, min(1.0, value)) * 32767))
    with tempfile.TemporaryDirectory() as tmp:
        wav = os.path.join(tmp, name + ".wav")
        with wave.open(wav, "wb") as w:
            w.setnchannels(1)
            w.setsampwidth(2)
            w.setframerate(RATE)
            w.writeframes(bytes(frames))
        target = os.path.join(OUT, name + ".caf")
        subprocess.run(["afconvert", "-f", "caff", "-d", "LEI16", wav, target], check=True)
        print("wrote", os.path.normpath(target), f"{duration * 1000:.0f} ms")


os.makedirs(OUT, exist_ok=True)
# Soft, bright click: two high partials, very fast decay.
render("check", 0.09, [tone(2093, 0, 0.09, 0.018, 0.30), tone(3136, 0, 0.09, 0.010, 0.12)], noise=0.10)
# Short major third, the upper note 70 ms later.
render("done", 0.42, [tone(1046.5, 0, 0.42, 0.12, 0.22), tone(1318.5, 0.07, 0.35, 0.12, 0.22),
                      tone(2093, 0.07, 0.35, 0.05, 0.06)])
