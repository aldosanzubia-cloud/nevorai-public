"""Original procedural 2-layer cloud art. Continuous spherical directions, no source imagery."""
import numpy as np
from PIL import Image
from pathlib import Path
W,H=1024,512
phi,theta=np.meshgrid((np.arange(W)+.5)/W*2*np.pi,(np.arange(H)+.5)/H*np.pi)
dx=np.sin(theta)*np.cos(phi); dy=np.cos(theta); dz=np.sin(theta)*np.sin(phi)
def ss(a,b,x):
 t=np.clip((x-a)/(b-a),0,1)
 return t*t*(3-2*t)
def noise(x,z,seed):
 # Periodic lattice hashed in world plane; no azimuth seam and no random per pixel.
 ix=np.floor(x).astype(np.int64);iz=np.floor(z).astype(np.int64)
 tx=x-ix;tz=z-iz;tx=tx*tx*(3-2*tx);tz=tz*tz*(3-2*tz)
 def h(a,b):
  v=np.sin(a*127.1+b*311.7+seed*19.19)*43758.5453
  return v-np.floor(v)
 return (h(ix,iz)*(1-tx)+h(ix+1,iz)*tx)*(1-tz)+(h(ix,iz+1)*(1-tx)+h(ix+1,iz+1)*tx)*tz
def fbm(x,z,seed):
 a=0
 for f,w in [(1,.50),(2,.25),(4,.125),(8,.075),(16,.05)]:
  a+=w*noise(x*f,z*f,seed+int(f))
 return a
# An actual horizontal-plane perspective gives smaller flatter shapes near horizon.
# The high second layer has a separate wind axis; both are static original art.
den=np.maximum(dy,.045); px=dx/den; pz=dz/den
q=px*.92+pz*.39;r=-px*.39+pz*.92
base_x=q*2.7; base_z=r*3.6
wx=base_x+1.0*(noise(base_x*.40,base_z*.40,31)-.5)
wz=base_z+.65*(noise(base_x*.42,base_z*.42,59)-.5)
main=fbm(wx,wz,72)
large=noise(base_x*.36,base_z*.36,21)
cover=ss(.50,.69,main+(.50-large)*.075)
# Wispy upper cloud strips with independent alignment and elongation.
u=(px*.46-pz*.89)*1.9+11.3; v=(px*.89+pz*.46)*5.4-5.6
wisps=ss(.56,.73,fbm(u,v,151))*.38
horizon=ss(.16,.37,dy)
# Cloud plane thin mist lightens toward the horizon without a hard edge.
alpha=(1-(1-cover*.78)*(1-wisps))*horizon
alpha=np.where(dy>0,alpha,0)
# Gentle internal density variation and warmer lit top of denser bodies.
lighting=np.clip(.76+.16*ss(.48,.75,main)+.06*(noise(wx*2,wz*2,91)-.5),.72,.99)
rgb=np.stack([lighting*.99,lighting,lighting*1.015],axis=-1)
rgb=np.where(alpha[...,None]>.001,rgb,np.ones_like(rgb)*.87)
rgba=np.concatenate([rgb,alpha[...,None]],axis=-1)
p=Path(__file__).parent/'candidate/aurora-pilot/assets/terrain/aurora-cloud-cover-v72.png'
Image.fromarray(np.uint8(np.rint(np.clip(rgba,0,1)*255)),'RGBA').resize((512,256),Image.Resampling.LANCZOS).save(p,optimize=True)
print(p,p.stat().st_size,'upper mean',float(alpha[:H//2].mean()),'max',float(alpha.max()))
