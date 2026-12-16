"""Five original deterministic synthesized spell cues (no third-party samples)."""
import math
import random
import struct
import wave
from pathlib import Path

out = Path(__file__).resolve().parents[1] / "assets/gems/audio"
out.mkdir(parents=True,exist_ok=True)
rate = 22050
for ix, (name, duration, lo, hi) in enumerate([
    ("corrosion_spear",.23,510,130),("earth_rend",.38,95,36),
    ("ember_field",.44,170,75),("blade_storm",.28,840,230),
    ("frost_nova",.38,900,1550),
]):
    rng = random.Random(301+ix)
    samples = []
    phase = 0.0
    smooth = 0.0
    for i in range(int(rate*duration)):
        t = i/rate
        x = t/duration
        phase += 2*math.pi*(lo+(hi-lo)*x)/rate
        smooth = smooth*.85 + rng.uniform(-1,1)*.15
        envelope = min(1,t/.012)*(1-x)**1.5
        if ix == 0: value = .55*math.sin(phase)+.35*smooth*math.sin(t*120)
        elif ix == 1: value = .7*math.sin(phase)+.4*smooth
        elif ix == 2: value = .38*math.sin(phase)+.7*smooth*(.5+.5*math.sin(t*87))
        elif ix == 3: value = .4*math.sin(phase)+.5*smooth*math.sin(t*65)
        else: value = .40*math.sin(phase)+.26*math.sin(phase*1.53)+.18*math.sin(phase*2.06)
        samples.append(int(max(-1,min(1,value*envelope*.55))*32767))
    with wave.open(str(out/(name+".wav")),"wb") as f:
        f.setparams((1,2,rate,0,"NONE","not compressed"))
        f.writeframes(struct.pack("<"+"h"*len(samples),*samples))
