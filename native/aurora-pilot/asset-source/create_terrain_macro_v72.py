"""Original 512x512 world-space macro tint of actual terrain. No acquired assets."""
import numpy as np
from PIL import Image
from pathlib import Path
p=Path(__file__).parent
N=512
X,Z=np.meshgrid(-64+(np.arange(N)+.5)*128/N,-24+(np.arange(N)+.5)*96/N)
def smooth(a,b,x):
 t=np.clip((x-a)/(b-a),0,1);return t*t*(3-2*t)
def value(x,z,seed):
 ix=np.floor(x).astype(int);iz=np.floor(z).astype(int);tx=x-ix;tz=z-iz
 tx=tx*tx*(3-2*tx);tz=tz*tz*(3-2*tz)
 def h(a,b):
  p=np.sin(a*127.1+b*311.7+seed*19.19)*43758.5453
  return p-np.floor(p)
 return (h(ix,iz)*(1-tx)+h(ix+1,iz)*tx)*(1-tz)+(h(ix,iz+1)*(1-tx)+h(ix+1,iz+1)*tx)*tz
# Nonperiodic landscape-scale moisture field, subdivided patch edges.
wx=X+.85*(value(X/6,Z/6,32)-.5)
wz=Z+.85*(value(X/6,Z/6,65)-.5)
broad=.53*value(wx/9.8,wz/9.8,72)+.31*value(wx/3.2,wz/3.2,73)+.16*value(wx/1.05,wz/1.05,74)
dry=smooth(.36,.74,broad)
damp=(1-smooth(.27,.52,broad))*.34
# Existing exact physical trail anchors (aurora_landscape.gd), no route edits.
routes=[[(.5,8),(.5,-4),(.5,-17.3)],[(.5,6),(-7,6),(-11.5,8.5),(-19.4,12),(-19.4,23),(-18,24)],[(-18,24),(-18,41.7),(-12,41.7),(-6,45),(.5,45)],[(.5,6),(7,4),(20.9,4),(21,12),(18,16),(18,24)],[(18,24),(18,40),(12,45),(6,45),(.5,45)],[(.5,40),(.5,45),(.5,48.4)]]
dist=np.full_like(X,1e6)
for route in routes:
 for a,b in zip(route,route[1:]):
  a=np.array(a); d=np.array(b)-a
  t=np.clip(((X-a[0])*d[0]+(Z-a[1])*d[1])/np.dot(d,d),0,1)
  dist=np.minimum(dist,np.hypot(X-a[0]-t*d[0],Z-a[1]-t*d[1]))
# Subtle irregular worn turf just outside paving; varying verge width avoids painted straight outlines.
jitter=value(X/.78,Z/.78,102)-.5
verge=(1-smooth(.83,1.65+jitter*.43,dist))*(.42+.42*value(X/2.2,Z/2.2,103))
# Neutral multiply in grass; warm brown and moss accents change hue but not fine tile.
# Bright green areas remain close to white in multiplier.
r=1-.04*dry-.08*damp-.10*verge
g=1-.29*dry-.10*damp-.23*verge
b=1-.19*dry-.10*damp-.19*verge
rgb=np.stack([r,g,b],-1)
# Exact boundaries of authored context coverage: fade multiplication smoothly
# to neutral at all outer edges (texture repeat can never create a hard seam).
edge=np.minimum.reduce([X+64,64-X,Z+24,72-Z])
fade=smooth(0,3.5,edge)[...,None]
rgb=1-(1-rgb)*fade
out=p/'repo/native/aurora-pilot/assets/terrain/aurora-earth-macro-v72.png'
Image.fromarray(np.uint8(np.clip(rgb*255+.5,0,255)),'RGB').save(out,optimize=True)
print(out.stat().st_size,'mean multiplier',rgb.mean(axis=(0,1)),'min RGB',rgb.min(axis=(0,1)),'dry mean',dry.mean(),'verge mean',verge.mean())
