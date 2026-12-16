"""Original glyphs and short synthesized warning, bell and dash sounds."""
from pathlib import Path
from math import sin, pi, exp
import wave,struct
out=Path(__file__).resolve().parents[1]/"assets/enemies"
glyphs={
"frenzy":'<path d="M34 3 10 35h19L23 61l31-37H35z"/>',
"plated":'<path d="M7 9 32 3l25 6v24Q54 49 32 61 10 49 7 33z M16 17v15q2 14 16 22 14-8 16-22V17l-16-4z" fill-rule="evenodd"/>',
"ward":'<path d="m32 2 23 14v30L32 62 9 46V16z M32 14 20 22v18l12 8 12-8V22z" fill-rule="evenodd"/><path d="m32 17 10 15-10 15-10-15z"/>',
"renewal":'<path d="M32 57C7 43 3 27 11 17q10-12 21 1 11-13 21-1c8 10 4 26-21 40z"/><path d="M29 18h6v11h11v6H35v11h-6V35H18v-6h11z" fill="#282828"/>',
"plague":'<path d="M11 39c-10-9 1-23 12-19 0-16 22-18 25 0 15-4 20 17 7 23H11z"/><circle cx="14" cy="53" r="5"/><circle cx="32" cy="56" r="6"/><circle cx="50" cy="51" r="4"/>',
"frost_ring":'<path d="M29 3h6v58h-6zM3 29h58v6H3zM10 14l4-4 40 40-4 4zM50 10l4 4-40 40-4-4z"/><circle cx="32" cy="32" r="11" fill="none" stroke="white" stroke-width="4"/>',
"thunder_pulse":'<path d="M2 34h16l8-19 9 35 8-23h19v6H48L34 63 23 28l-3 12H2z"/>',
"reinforce":'<circle cx="32" cy="15" r="10"/><path d="M18 29h28l8 30H10z"/><path d="M4 12h5v14h9v5H9v12H4zm51 0h5v14h4v5h-4v12h-5z"/>',
}
for key,svg in glyphs.items():
    (out/"icons"/(key+".svg")).write_text('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64"><g fill="white">'+svg+'</g></svg>\n')
for key,duration,hz,glide in [("enemy_warning",0.22,390,420),("enemy_bell",0.40,320,-40),("enemy_dash",0.24,180,900)]:
    rate=16000
    with wave.open(str(out/"audio"/(key+".wav")),"wb") as w:
        w.setparams((1,2,rate,0,"NONE","not compressed"))
        data=[]
        for i in range(int(rate*duration)):
            t=i/rate
            phase=2*pi*(hz*t+glide*t*t/2)
            v=(sin(phase)+0.25*sin(2.5*phase))*min(1,t*100)*exp(-t*10)*min(1,(duration-t)*40)
            data.append(struct.pack("<h",int(v*8500)))
        w.writeframes(b"".join(data))
