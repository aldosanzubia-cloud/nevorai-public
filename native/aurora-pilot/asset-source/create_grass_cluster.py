"""Generate original hand-synthesized curved grass leaves, no external assets."""
import math, random
from pathlib import Path
from PIL import Image, ImageDraw
rng=random.Random(1242501)
S=1024; N=256
im=Image.new("RGBA",(S,S)); draw=ImageDraw.Draw(im)
# A cluster with 25 narrow individual ribbons, rooted in the bottom 8%.
for i in range(25):
    rootx=rng.uniform(.40,.60)
    rooty=rng.uniform(.91,.98)
    height=rng.uniform(.43,.83)
    endx=min(.95,max(.05,rootx+rng.uniform(-.43,.43)))
    width=rng.uniform(.014,.027)
    curve=rng.uniform(-.1,.1)
    points=[]; widths=[]
    for j in range(15):
        t=j/14
        x=rootx+(endx-rootx)*t*t+curve*math.sin(math.pi*t)
        y=rooty-height*t
        # tapered and curled blades, no spear-shaped filled foliage mass
        w=width*(.57+.43*math.sin(math.pi*t))*(1-t)**.82
        points.append((x,y));widths.append(w)
    left=[];right=[]
    for j,(x,y) in enumerate(points):
        prev=points[max(j-1,0)];nxt=points[min(j+1,14)]
        vx=nxt[0]-prev[0];vy=nxt[1]-prev[1]; ln=max(math.hypot(vx,vy),.001)
        nx=-vy/ln;ny=vx/ln
        w=widths[j]
        left.append(((x+nx*w)*S,(y+ny*w)*S));right.append(((x-nx*w)*S,(y-ny*w)*S))
    r,g,b=rng.randint(46,89),rng.randint(93,153),rng.randint(22,51)
    draw.polygon(left+right[::-1],fill=(r,g,b,255))
    # vein and light tip detail painted inside the leaf, not new triangles
    draw.line([(x*S,y*S) for x,y in points], fill=(min(r+19,255),min(g+19,255),b+7,255), width=2)
im.resize((N,N),Image.Resampling.LANCZOS).save(Path(__file__).parent.parent/"assets/terrain/aurora-grass-cluster.png",optimize=True)
