"""Original synthesized pickup and loot chimes, with no third-party samples."""
from math import exp, pi, sin
from pathlib import Path
import struct
import wave

out = Path(__file__).resolve().parents[1] / "assets/loot/audio"
out.mkdir(parents=True, exist_ok=True)
rate = 16000
for name, duration, notes in [
    ("pickup", 0.16, [(0.0, 740), (0.045, 988)]),
    ("rare_drop", 0.29, [(0.0, 440), (0.055, 660), (0.11, 880)]),
    ("unique_drop", 0.47, [(0.0, 196), (0.07, 392), (0.13, 587), (0.21, 784)]),
]:
    pcm = bytearray()
    for i in range(int(rate * duration)):
        t = i / rate
        sample = 0.0
        for onset, hz in notes:
            elapsed = t - onset
            if elapsed >= 0:
                envelope = min(1, elapsed * 140) * exp(-elapsed * 15)
                sample += (sin(2*pi*hz*elapsed) + 0.22*sin(4*pi*hz*elapsed)) * envelope
        sample *= min(1, (duration - t) * 90)
        pcm.extend(struct.pack("<h", int(max(-1, min(1, sample * 0.27)) * 32767)))
    with wave.open(str(out / f"{name}.wav"), "wb") as handle:
        handle.setparams((1,2,rate,0,"NONE","not compressed"))
        handle.writeframes(pcm)
