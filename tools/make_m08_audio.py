"""Twenty-two original deterministic synthesized spell cues (no third-party samples)."""
import math
import random
import struct
import wave
from pathlib import Path

out = Path(__file__).resolve().parents[1] / "assets/gems/audio"
out.mkdir(parents=True,exist_ok=True)
rate = 22050
for ix, (name, duration, lo, hi) in enumerate([
    ("edge_thrust",0.22,130,70),
    ("armor_hammer",0.26,303,363),
    ("return_blade",0.29,476,656),
    ("rift_slash",0.33,649,949),
    ("magma_star",0.36,822,142),
    ("crystal_arrow",0.22,995,435),
    ("storm_orb",0.26,268,728),
    ("venom_rain",0.29,441,1021),
    ("bone_fan",0.33,614,214),
    ("flame_wall",0.36,787,507),
    ("static_domain",0.22,960,800),
    ("miasma",0.26,233,1093),
    ("crystal_armor",0.29,406,286),
    ("bone_servant",0.33,579,579),
    ("ash_archer",0.36,752,872),
    ("soul_golem",0.22,925,1165),
    ("earth_trap",0.26,198,358),
    ("frost_trap",0.29,371,651),
    ("venom_trap",0.33,544,944),
    ("burn_pillar",0.36,717,137),
    ("arc_monolith",0.22,890,430),
    ("ward_monolith",0.26,163,723),
]):
    rng = random.Random(801+ix)
    samples = []
    phase = 0.0
    smooth = 0.0
    for i in range(int(rate*duration)):
        t = i/rate
        x = t/duration
        phase += 2*math.pi*(lo+(hi-lo)*x)/rate
        smooth = smooth*.85 + rng.uniform(-1,1)*.15
        envelope = min(1,t/.012)*(1-x)**1.5
        if ix % 5 == 0: value = .55*math.sin(phase)+.35*smooth*math.sin(t*120)
        elif ix % 5 == 1: value = .7*math.sin(phase)+.4*smooth
        elif ix % 5 == 2: value = .38*math.sin(phase)+.7*smooth*(.5+.5*math.sin(t*87))
        elif ix % 5 == 3: value = .4*math.sin(phase)+.5*smooth*math.sin(t*65)
        else: value = .40*math.sin(phase)+.26*math.sin(phase*1.53)+.18*math.sin(phase*2.06)
        samples.append(int(max(-1,min(1,value*envelope*.55))*32767))
    with wave.open(str(out/(name+".wav")),"wb") as f:
        f.setparams((1,2,rate,0,"NONE","not compressed"))
        f.writeframes(struct.pack("<"+"h"*len(samples),*samples))
