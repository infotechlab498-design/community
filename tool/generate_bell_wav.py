import math
import os
import shutil
import struct
import wave

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
paths = [
    os.path.join(ROOT, "android", "app", "src", "main", "res", "raw"),
    os.path.join(ROOT, "assets", "sounds"),
    os.path.join(ROOT, "ios", "Runner"),
]
for path in paths:
    os.makedirs(path, exist_ok=True)

out = os.path.join(ROOT, "assets", "sounds", "water_supply_bell.wav")
sr = 22050
duration = 0.9
n = int(sr * duration)
freqs = [880.0, 1320.0]
samples = []
for i in range(n):
    t = i / sr
    env = math.exp(-3.5 * t)
    attack = min(1.0, t / 0.01)
    val = 0.0
    for f in freqs:
        amp = 0.55 if f == freqs[0] else 0.35
        val += math.sin(2 * math.pi * f * t) * amp
    val += 0.12 * math.sin(2 * math.pi * 1760 * t) * math.exp(-6 * t)
    sample = max(-1.0, min(1.0, val * env * attack * 0.55))
    samples.append(int(sample * 32767))

with wave.open(out, "w") as w:
    w.setnchannels(1)
    w.setsampwidth(2)
    w.setframerate(sr)
    w.writeframes(b"".join(struct.pack("<h", s) for s in samples))

android_raw = os.path.join(
    ROOT, "android", "app", "src", "main", "res", "raw", "water_supply_bell.wav"
)
ios_path = os.path.join(ROOT, "ios", "Runner", "water_supply_bell.wav")
shutil.copyfile(out, android_raw)
shutil.copyfile(out, ios_path)
print(f"wrote {out} ({os.path.getsize(out)} bytes)")
