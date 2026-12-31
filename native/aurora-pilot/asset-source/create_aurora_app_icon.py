"""Original NÉVORAI Aurora pilot app mark; no external artwork."""
from PIL import Image, ImageDraw
import math
from pathlib import Path
N=1024
im=Image.new('RGB',(N,N))
px=im.load()
for y in range(N):
 for x in range(N):
  a=max(0.0,1.0-math.hypot((x-512)/680,(y-440)/670))
  px[x,y]=(int(7+11*a),int(15+46*a),int(25+54*a))
d=ImageDraw.Draw(im)
# Orbit behind an original stylized A-shaped beacon, generous safe-area margins.
d.ellipse((183,250,841,774),outline=(30,104,110),width=11)
d.arc((183,250,841,774),207,339,fill=(103,222,213),width=20)
d.arc((183,250,841,774),20,90,fill=(40,137,151),width=15)
d.polygon([(512,180),(785,739),(643,739),(512,464),(381,739),(239,739)],fill=(181,244,230))
d.polygon([(512,180),(785,739),(643,739),(512,464)],fill=(74,204,188))
d.polygon([(370,624),(654,624),(609,706),(415,706)],fill=(241,201,113))
d.ellipse((774,265,812,303),fill=(241,201,113))
out=Path(__file__).resolve().parents[1]/'assets'/'aurora-app-icon.png'
im.resize((512,512),Image.Resampling.LANCZOS).save(out,optimize=True)
