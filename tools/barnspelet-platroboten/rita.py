#!/usr/bin/env python3
"""Plåtroboten – den onda leksaken (slutbossen i slottet) i A Boy to the Rescue, ritad i kod.

    python3 tools/barnspelet-platroboten/rita.py [ut.png]     (standard: platroboten.png bredvid skriptet)

Figuren ritas som SVG där 1 enhet = 1 pixel i spelet, tas upp i 8x med Chromium (Playwright för Node) och
varje 8x8-ruta blir den vanligaste färgen i rutan (mörk kontur vinner från 42 %) – skarpa pixlar utan
kantutjämning. Nya lägen (går, träffad, fjädern slut …): ändra bara de delar som rör sig i robot().
"""
import subprocess
import sys
import tempfile
from collections import Counter
from pathlib import Path

from PIL import Image

W, H, K = 170, 164, 8  # ritytan i spelpixlar, förstoringen


class S:
    def __init__(s): s.o=[];s.n=0
    def part(s,d,fill,sh=(),ol="#2a1030",w=2.2):
        s.n+=1
        s.o.append(f'<clipPath id="c{s.n}"><path d="{d}"/></clipPath><path d="{d}" fill="{fill}"/><g clip-path="url(#c{s.n})">'+''.join(f'<path d="{a}" fill="{c}"/>' for a,c in sh)+f'</g><path d="{d}" fill="none" stroke="{ol}" stroke-width="{w}" stroke-linejoin="round"/>')
    def fill(s,d,c): s.o.append(f'<path d="{d}" fill="{c}"/>')
    def line(s,d,c="#2a1030",w=1.5): s.o.append(f'<path d="{d}" fill="none" stroke="{c}" stroke-width="{w}" stroke-linecap="round" stroke-linejoin="round"/>')
def el(x,y,a,b=None):
    b=b or a
    return f"M{x-a} {y}a{a} {b} 0 1 0 {2*a} 0a{a} {b} 0 1 0 {-2*a} 0Z"
def ball(s,x,y,r,c,d,l,ol="#2a1030"):
    s.part(el(x,y,r),d,[(el(x-r*.22,y-r*.22,r*.85),c),(el(x-r*.4,y-r*.45,r*.28),l)],ol)

def robot():
    s=S(); O="#122238"
    T,Td,Tl="#3aa7a8","#1f6a7c","#86e0d0"; B,Bd,Bl="#e8a634","#a85e1e","#ffe08a"; R,Rd,Rl="#c23a5a","#7c1f48","#ee6f80"
    # nyckeln i ryggen
    s.part("M112 82h18v11h-18z",B,[],O)
    s.part("M126 87C124 70 146 66 148 80C149 85 144 87 140 87.500C144 88 149 91 148 97C146 110 124 106 126 87Z",B,[("M138 60h20v60h-20z","#c8842a"),("M143 60h20v60h-20z",Bd),(el(131,79,2,5),Bl),(el(131,99,1.8,3),Bl)],O)
    s.part(el(138,79,4,4),"#5d7f9c",[],O,1.6); s.part(el(138,96,4,4),"#5d7f9c",[],O,1.6)
    # trasig mantel
    s.part("M44 68C36 92 30 116 20 142L34 136L38 148L52 138L62 150L76 140L90 151L100 138L114 147L118 134L134 136C126 112 118 90 108 68Z",R,
      [("M44 68C44 100 38 130 36 156H14Z","#9c2c50"),("M40 90C36 112 30 130 26 150H14Z",Rd),("M44 118h66v40h-66z","#9c2c50"),("M48 118h60v16h-60z",Rd),("M58 130l-5 26h7l4 -26zM84 130l4 26h7l-4 -26z",R),("M108 70C110 100 112 130 110 156H98Z",Rd),("M112 84L132 140L122 138Z",Rl)],O)
    s.part("M113 112l8 0l1 9l-9 0z","#e8c86a",[],O,1.3); s.line("M115 115v3M119 115v3","#8a5a20",1)
    # ben
    for x in(58,92):
        for y in(120,126,132): s.part(f"M{x-7} {y}h14v7h-14z","#8e9ab4",[(f"M{x+2} {y-1}h8v9h-8z","#56607e")],O,1.7)
        s.part(f"M{x-14} 158C{x-15} 146 {x-8} 139 {x} 139C{x+8} 139 {x+13} 146 {x+13} 158Z",B,[(f"M{x+3} 136h14v24h-14z",Bd),(f"M{x-16} 154h32v6h-32z",Bd),(f"M{x-3} 138h8v16h-8z","#d08c28"),(f"M{x-10} 149C{x-9} 143 {x-5} 141 {x-1} 141L{x-5} 146L{x-7} 151Z",Bl),(el(x-6,144,1.4),"#fff6d0")],O)
    # kropp
    s.part("M46 72Q46 68 50 68H102Q106 68 106 72L109 116Q109 121 104 121H48Q43 121 43 116Z",T,
      [("M84 60h32v70h-32z","#2c8894"),("M95 60h24v70h-24z",Td),("M103 60h16v70h-16z","#184f66"),("M40 111h62l-3 12h-60z","#2c8894"),("M40 116h80v10h-80z",Td),("M47 71h9v40h-9z","#5cc4bc"),("M49 73h4v32h-4z",Tl),("M49 73h2.500v12h-2.500z","#d2fff0"),("M56 74h30v2h-30z","#5cc4bc")],O)
    s.part("M58 80H92V106H58Z","#22405c",[("M58 80h34v4h-34z","#14283e")],O)
    # mätare + lampor
    s.part(el(75,93,9.5),"#fff2cc",[("M75 80h14v26h-14z","#e6cf98")],O,1.8); [s.fill(el(x,y,.8),"#8a7a5a") for x,y in((68,94),(70,88),(75,86),(80,88),(82,94))]; s.line("M75 94L70 89","#c23a5a",2); s.fill(el(75,94,1.6),O)
    for x,c in((62,"#ff6a5a"),(88,"#7ee05a")): s.fill(el(x,86,2),c)
    for x,y in((50,112),(101,112),(101,75)): s.fill(el(x,y,1.8),Bl if x<90 else B)
    # armar av slang
    def hose(pts):
        for x,y in pts: ball(s,x,y,6,"#a9b4cc","#5c6684","#e6ecfa",O)
    hose([(112,82),(118,90),(121,99),(119,108)])
    s.part("M112 112C108 122 112 130 117 130L117 123L121 123L122 130C129 128 130 118 126 111Z",B,[("M120 108h14v26h-10z",Bd)],O)
    hose([(40,82),(33,88),(27,83),(23,75)])
    # nallen han håller i örat
    b,bd,bl="#b8703a","#7c4220","#e0a468"
    ball(s,10,68,4,b,bd,bl,"#3c1c14")
    s.part(el(17,78,10,9),b,[("M19 66h14v26h-12z",bd)],"#3c1c14"); ball(s,24,69,4,b,bd,bl,"#3c1c14")
    s.part(el(15,81,4.6,3.6),bl,[],"#3c1c14",1); s.fill(el(15,79.5,1.7,1.3),"#2a1210"); s.fill(el(12,76,1.3,1.6),"#2a1210"); s.fill(el(20,76,1.3,1.6),"#2a1210")
    s.part("M9 90C8 86 26 86 26 90L27 101C25 107 10 107 8 101Z",b,[("M19 84h12v28h-12z",bd),(el(16,98,5,5),bl)],"#3c1c14")
    s.line("M16 94V102","#8a5228",1); s.line("M13 83.500Q15 81.800 17 83.500","#2a1210",1)
    for x in(9,25): ball(s,x,106,4.5,b,bd,bl,"#3c1c14")
    for x in(6,29): ball(s,x,93,3.8,b,bd,bl,"#3c1c14")
    s.part("M16 70C14 62 19 56 25 57C31 58 32 66 27 71L25 65L21 65L20 71Z",B,[("M24 55h12v18h-10z",Bd)],O)
    # knut på manteln
    s.part("M48 66H104V73H48Z",R,[("M80 64h30v12h-30z",Rd)],O)
    # huvud
    s.part("M70 12h12v8h-12z","#8e9ab4",[],O); 
    s.part("M56 20L52 6L63 13L70 3L76 12L84 3L90 13L101 6L97 20Z",B,[("M80 0h26v24h-26z",Bd),("M57 14.500h20v2.500h-20z",Bl),("M70 5L66 14h4z",Bl),(el(63.5,16.5,0.1),B)],O)
    s.part("M42 26Q42 18 50 18H102Q110 18 110 26V58Q110 66 102 66H50Q42 66 42 58Z",T,
      [("M88 10h30v64h-30z","#2c8894"),("M99 10h20v64h-20z",Td),("M105 10h14v64h-14z","#184f66"),("M40 59h62v8h-62z","#2c8894"),("M40 63h80v8h-80z",Td),("M45 21h48v5h-48zM45 21h6v34h-6z","#5cc4bc"),("M46 21h40v3h-40zM46 21h3.500v26h-3.500z",Tl),("M46 21h12v2h-12z","#d2fff0")],O)
    s.part("M109 34h6v16h-6z",Bd,[],O); s.part("M37 34h6v16h-6z",B,[],O)
    for x,y in((47,63),(105,63),(105,23)): s.fill(el(x,y,1.7),"#184f66"); s.fill(el(x-.4,y-.4,1),Bl if x<90 else B)
    s.line("M93 21L96 25L94 28","#184f66",1.2)
    # lysande öga + påsydd knapp
    s.part(el(61,38,10.5),"#22405c",[],O); s.part(el(61,38,7.5),"#ffd83a",[(el(59,36,4.5),"#fff6b0"),("M50 42h24v8h-24z","#f08a24")],O,1.2); s.fill(el(58,38,2.8,3.4),"#8a1a20"); s.fill(el(56.8,36.3,1.1),"#fff")
    ball(s,90,38,9,"#ea7a9a","#a83a68","#ffc4d0",O); s.line("M87 35L93 41M93 35L87 41","#5a1438",1.8)
    s.fill("M47 24L72 32V37L47 29Z",O); s.fill("M79 32L103 24V29L79 37Z",O)
    # mun: rundade tänder i ett snett flin
    s.part("M55 51C66 54 86 54 97 50C101 50 101 55 99 58C96 63 88 64 76 64C64 64 56 63 53 58C51 54 52 51 55 51Z","#14283e",[("M60 65C68 60.5 84 60.5 92 65Z","#b8405a")],O,1.8)
    for x,y,h in((57,52,5),(64,53,6),(71,53.4,6),(78,53.4,6),(85,53,6),(92,51.6,5)):
        s.fill(f"M{x-2.9} {y}H{x+2.9}V{y+h-2.5}Q{x+2.9} {y+h} {x} {y+h}Q{x-2.9} {y+h} {x-2.9} {y+h-2.5}Z","#f4f8ff"); s.fill(f"M{x+1.2} {y}H{x+2.9}V{y+h-2.5}L{x+1.2} {y+h-1}Z","#b8c6de")
    s.line("M55 51C66 54 86 54 97 50",O,1.8)
    s.line("M50 48C49 51 50 53 52 54M102 47C103 50 102 53 100 54",Td,1.5)
    return s

RENDER = """const{chromium}=require('playwright');(async()=>{const b=await chromium.launch();
const p=await b.newPage({viewport:{width:%d,height:%d},deviceScaleFactor:%d});await p.goto('file://'+process.argv[2]);
await p.screenshot({path:process.argv[3],omitBackground:true});await b.close()})()""" % (W, 2 * H, K)  # figuren ligger H ner på sidan: samma avrundning som bilden användaren godkände


def lum(c):
    return .3 * c[0] + .59 * c[1] + .11 * c[2]


def pixelate(big):
    out, px = Image.new("RGBA", (W, H)), big.load()
    for y in range(H):
        for x in range(W):
            c = Counter(px[x * K + a, y * K + b] for a in range(K) for b in range(K))
            best = c.most_common(1)[0]
            dark = [(k, v) for k, v in c.items() if k[3] > 200 and lum(k) < 42]
            if dark and max(dark, key=lambda q: q[1])[1] >= K * K * .42:
                best = max(dark, key=lambda q: q[1])
            out.putpixel((x, y), best[0] if best[0][3] > 127 else (0, 0, 0, 0))
    return out.crop(out.getbbox())


def main(draw=robot, default=Path(__file__).with_name("platroboten.png")):
    target = Path(sys.argv[1]) if len(sys.argv) > 1 else default
    svg = (f'<body style="margin:0;background:transparent"><svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H}" '
           f'viewBox="0 0 {W} {H}" shape-rendering="crispEdges" style="display:block;padding-top:{H}px">{"".join(draw().o)}</svg>')
    with tempfile.TemporaryDirectory() as tmp:
        page, js, big = (Path(tmp) / n for n in ("f.html", "r.js", "big.png"))
        page.write_text(svg)
        js.write_text(RENDER)
        subprocess.run(["node", str(js), str(page), str(big)], check=True)
        image = pixelate(Image.open(big).convert("RGBA").crop((0, H * K, W * K, 2 * H * K)))
    image.save(target)
    print(target, image.size)


if __name__ == "__main__":
    main()
