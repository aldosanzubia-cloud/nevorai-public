"""Original NÉVORAI graphic identity; no fetched images or font redistribution."""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont
import hashlib
root=Path(__file__).resolve().parent
im=Image.new("RGB",(1024,512),(23,35,38))
d=ImageDraw.Draw(im)
bold="/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"
regular="/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf"
def font(n,b=True):return ImageFont.truetype(bold if b else regular,n)
def tile(box,title,sub,accent=(119,199,184),logo=False):
 x,y,w,h=box
 d.rectangle((x+4,y+4,x+w-5,y+h-5),fill=(24,39,43),outline=(118,142,140),width=2)
 d.rectangle((x+12,y+13,x+19,y+h-14),fill=accent)
 a=x+31
 if logo:
  cy=y+h//2
  d.polygon([(a,cy),(a+19,cy-28),(a+38,cy),(a+19,cy+28)],outline=accent,width=3)
  d.line([(a+19,cy-14),(a+19,cy+14),(a+30,cy+14)],fill=(238,220,180),width=4)
  a+=55
 d.text((a,y+17),title,font=font(37 if w>=450 else 25),fill=(237,230,213))
 d.text((a,y+h-34),sub,font=font(17,False),fill=accent)
tile((0,0,512,128),"LÚMINA","MERCADO • RECURSOS",logo=True)
tile((512,0,512,128),"ESCÁNER","PULSO / 115 VÉLIX",(107,223,199))
tile((0,128,512,128),"SUMINISTROS","01  •  PROVISIONES",(199,159,89))
tile((512,128,512,128),"COMPONENTES","02  •  TECNOLOGÍA",(107,223,199))
for i,(name,col) in enumerate([("FIBRA",(203,166,89)),("GEL",(112,208,186)),("NÚCLEO",(124,169,200)),("AGUA",(95,193,207)),("MINERAL",(220,182,113)),("CELDA",(200,133,91)),("KIT",(134,190,167)),("CARGA",(169,158,205))]):
 x=(i%4)*256;y=256+(i//4)*128
 d.rectangle((x+4,y+4,x+251,y+123),fill=(36,47,45),outline=col,width=3)
 d.rectangle((x+13,y+14,x+65,y+82),fill=col)
 d.polygon([(x+39,y+25),(x+55,y+48),(x+39,y+71),(x+23,y+48)],outline=(36,47,45),width=4)
 d.text((x+78,y+32),name,font=font(18),fill=(237,230,213))
 d.text((x+78,y+65),f"L-0{i+1}",font=font(13,False),fill=col)
 for a in range(9):d.line((x+18+a*5,y+97,x+18+a*5,y+109),fill=col,width=(1+a%3))
 d.text((x+80,y+96),"LÚMINA",font=font(11,False),fill=(162,177,166))
p=root/"market-identity-atlas.png";im.save(p,optimize=True)
print("atlas",p.stat().st_size,hashlib.sha256(p.read_bytes()).hexdigest())
