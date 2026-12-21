#!/usr/bin/env python3
"""Muffinsgoblinen – loggans goblin som pixelfigur, i samma stil som Plåtroboten.

    python3 tools/goblin-maskot/rita.py [ut.png]     (standard: goblin.png bredvid skriptet)

Hjälparna och pixlingen: tools/barnspelet-platroboten/rita.py. Loggan (goblincakes.svg) är oförändrad.
"""
import importlib.util
from pathlib import Path

spec = importlib.util.spec_from_file_location(
    "platrobot", Path(__file__).resolve().parent.parent / "barnspelet-platroboten" / "rita.py")
platrobot = importlib.util.module_from_spec(spec)
spec.loader.exec_module(platrobot)
S, ball, el = platrobot.S, platrobot.ball, platrobot.el


def goblin():
    s=S(); O="#0f1a3a"
    F,Fm,Fd,Fx="#e6ecf5","#c3d0e8","#94a8d2","#6a7db0"; W="#ffffff"
    B,Bm,Bd,Bx,Bl="#2f6fed","#2559c8","#1c429c","#142f72","#6fa2ff"
    C,Cd,Cl="#e2a052","#a8642c","#ffd08a"; G,Gd,Gl="#c9d2e6","#76839f","#ffffff"
    # fötter
    for x in(66,100):
        s.part(f"M{x-13} 160C{x-15} 151 {x-7} 147 {x} 147C{x+7} 147 {x+13} 151 {x+12} 160Z",F,[(f"M{x+3} 145h14v18h-14z",Fd),(f"M{x-16} 156h32v6h-32z",Fm),(f"M{x+3} 156h14v6h-14z",Fx),(el(x-6,152,2.5,1.6),W)],O)
        s.line(f"M{x-5} 156v3M{x+1} 156v3",O,1.2)
    # öron (bakom huvudet)
    s.part("M50 72C34 66 16 50 3 28C22 32 42 42 54 54Z",F,[("M3 28C22 48 36 60 54 68L50 80L20 60Z",Fd),("M6 30C22 34 40 43 52 54L52 57C38 48 22 38 6 32Z",W)],O)
    s.part("M46 64C34 58 24 48 17 39C28 43 40 50 48 57Z","#8fb4ff",[("M17 39C28 50 36 56 48 62L44 68L24 52Z","#5a82e0")],"#5470b8",1.2)
    s.part("M116 72C132 66 150 50 163 28C144 32 124 42 112 54Z",Fm,[("M163 28C144 48 130 60 112 68L116 80L146 60Z",Fx),("M160 30C144 34 126 43 114 54L114 57C128 48 144 38 160 32Z",F)],O)
    s.part("M120 64C132 58 142 48 149 39C138 43 126 50 118 57Z","#7a9ff0",[("M149 39C138 50 130 56 118 62L122 68L142 52Z","#4668c4")],"#4a62a8",1.2)
    s.part(el(139,55,4.5,5),(  "#f2b52c"),[(el(140.5,57,4,4.5),"#b8701c")],O,1.6); s.fill(el(139,54,1.7,2.2),"#6a7db0")
    # muffinsform
    s.part("M42 104H124L115 152H51Z",B,
      [("M92 100h40v56h-40z",Bm),("M106 100h30v56h-30z",Bd),("M49 100h6l5 54h-7z",Bl),("M46 146h80v10h-80z",Bd),("M100 146h30v10h-30z",Bx)],O)
    for a,b in((57,62),(70,73),(83,83),(96,93),(109,104)): s.line(f"M{a} 110L{b} 151",Bx,2.4); 
    for a,b in((60,65),(73,76),(86,86),(99,96)): s.line(f"M{a} 112L{b} 145","#4d86f8" if a<90 else B,1.2)
    # kaka som tittar fram
    s.part("M40 96C60 90 106 90 126 96L125 107C122 111 118 106 114 109C110 112 106 107 101 109C96 112 91 107 86 109C81 112 76 107 71 109C66 112 61 107 56 109C50 112 44 110 41 106Z",C,[("M92 88h40v26h-40z",Cd),("M44 99h40v2h-40z",Cl),(el(56,104,1.5),Cd),(el(70,104,1.2),Cd),(el(84,105,1.4),Cd)],O)
    # huvud = glasyr med rinnande kant
    s.part("M83 10C88 4 96 4 98 9C95 10 93 13 94 17C114 23 125 44 127 66C129 78 131 88 128 95C126 101 119 101 117 95C115 91 111 92 110 97C109 107 99 107 98 98C97 93 92 93 91 97C90 103 82 103 81 97C80 92 75 92 74 98C73 110 62 110 61 99C60 93 56 92 54 96C51 102 42 102 39 95C36 88 38 78 39 66C41 42 54 20 83 10Z",F,
      [("M100 14C116 32 118 66 104 110H134V20Z",Fm),("M112 28C122 50 122 80 114 108H136V28Z",Fd),("M36 88C60 96 100 96 132 86V112H36Z",Fm),("M106 90L132 82V112H106Z",Fd),
       ("M46 58C48 42 56 29 70 22C62 34 56 46 54 60Z",W),(el(51,67,2.2,3.5),W),("M83 10C88 4 96 4 98 9C93 8 90 12 90 18L78 14Z",W),
       (el(45,95,2,3),W),(el(66,102,2,3.500),W),(el(84,98,1.5,2),W)],O)
    s.line("M76 19C86 24 100 25 110 31",Fm,1.6); s.line("M60 33C70 31 78 32 84 35",Fm,1.4)
    # strössel
    for x1,y1,x2,y2,c in((70,24,74,22,"#2f6fed"),(88,17,90,21,"#ff6f91"),(101,27,105,27,"#ffc93c"),(60,40,62,37,"#ffc93c"),(81,30,85,31,"#4fd08a"),(110,42,112,46,"#ff6f91"),(97,37,99,35,"#2f6fed")):
        s.line(f"M{x1} {y1}L{x2} {y2}",O,3.6); s.line(f"M{x1} {y1}L{x2} {y2}",c,2)
    # ögon: loggans sneda blick, med glöd
    s.part("M53 48L80 60C80 71 70 75 63 71C56 67 53 58 53 48Z","#fff",[("M50 44L82 58V63L50 51Z","#b8c6e6")],O,2)
    s.part("M115 48L88 60C88 71 98 75 105 71C112 67 115 58 115 48Z","#fff",[("M118 44L86 58V63L118 51Z","#b8c6e6"),("M108 50h10v26h-10z","#d5def0")],O,2)
    for x in(68,96):
        s.fill(el(x,65,5,6),O); s.fill(el(x,66.5,3.6,4),B); s.fill(el(x,68,2,1.8),Bl); s.fill(el(x-1.8,62.5,1.5),W)
    s.fill("M48 42L82 56V61L49 48Z",O); s.fill("M120 42L86 56V61L119 48Z",O)
    for x,c in((52,"#b9c4ee"),(111,"#8b9bd6")): s.fill(el(x,78,4.5,2.600),c)
    # flin med betar
    s.part("M60 77C72 82 96 82 109 75C109 87 99 94 85 94C71 94 62 88 60 77Z","#1a1238",[(el(87,95,12,6),"#ff6f91"),(el(84,92,5,2),"#ffa3b8")],O,1.8)
    s.fill("M62.5 78.500C66 80 69 80.500 71.500 81L68 88Z",W); s.fill("M106.500 77C103 78.500 100 79.500 97.500 80L102 87.500Z",W)
    s.fill("M75 81H81V84Q78 86 75 84Z",F); s.fill("M83 81H89V84Q86 86 83 84Z",Fm)
    s.line("M57 75L60 77.500M112 73L109 75.500",O,2)
    # höger arm i sidan
    s.part("M119 103L132 104C143 107 148 113 145 118C141 123 132 126 124 128L121 120C127 118 131 116 133 114C129 112 124 112 118 112Z",Fm,[("M133 113L150 108V130H120L122 121Z",Fd),("M119 104L132 105.500L138 108L120 107Z",F)],O)
    s.part(el(117,124,8,7),F,[("M112 126h16v8h-18z",Fm),(el(114,120,3,1.6),W)],O); s.line("M111 123h6M111 127h6",Fx,1.2)
    # tårtgaffel som treudd
    s.part("M22 92h5v62h-5z",G,[("M25 90h4v66h-4z",Gd)],O,1.8)
    s.part("M12 66h4V80h3V64h5.500V80h3V64h5.500V80h3V66h4V84C39 91 33 94 27 94H22C16 94 11 91 11 84Z".replace("h4V84C39","h1V84C37"),G,[("M27 60h16v36h-16z",Gd),("M13 82C14 88 18 90 22 91L20 92C14 92 12 88 12 82Z",Gl)],O,1.8)
    s.part("M44 104C36 103 28 107 25 112L29 121C35 121 41 119 46 117Z",F,[("M24 114h26v10h-26z",Fd)],O)
    s.part(el(25,116,8.5,7.5),F,[("M14 118h24v8h-24z",Fm),(el(22,112,3,1.6),W)],O); s.line("M19 114.500h8M19 118.500h8",Fx,1.2)
    return s


if __name__ == "__main__":
    platrobot.main(goblin, Path(__file__).with_name("goblin.png"))
