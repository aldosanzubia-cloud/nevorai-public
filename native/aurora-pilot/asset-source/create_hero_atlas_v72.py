#!/usr/bin/env python3
"""Original NÉVORAI textile atlas; deterministic and offline. No external art."""
from pathlib import Path
import numpy as np
from PIL import Image
import hashlib,json
ROOT=Path(__file__).resolve().parents[1]/'assets/hero'
ROOT.mkdir(parents=True,exist_ok=True)
W,H=1024,512
PAD=5
rng=np.random.default_rng(722718)
albedo=np.ones((H,W,3),np.float32)*.96
height=np.zeros((H,W),np.float32)
rough=np.ones((H,W),np.float32)*.82
metal=np.ones((H,W),np.float32)*.015
bounds=[((-0.535,0.,-.350),(.535,1.470,.140)),((-.127,.933,.080),(.124,1.340,.196))]
def smooth(a,b,v):
 t=np.clip((v-a)/(b-a),0,1);return t*t*(3-2*t)
def line(x,o,width,blur):
 return 1-smooth(width,width+blur,np.abs(x-o))
def gate(v,lo,hi,f=.008):
 return smooth(lo-f,lo+f,v)*(1-smooth(hi-f,hi+f,v))
def rect(x,y,left,right,bottom,top,fade=.006):
 return gate(x,left,right,fade)*gate(y,bottom,top,fade)
def outline(x,y,l,r,b,t,w=.004):
 return np.clip(rect(x,y,l,r,b,t,w)-rect(x,y,l+w*2,r-w*2,b+w*2,t-w*2,w),0,1)
def blend(field,mask,val):
 if field.ndim==3:
  field[:]=field*(1-mask[:,:,None])+np.asarray(val,dtype=np.float32)*mask[:,:,None]
 else:field[:]=field*(1-mask)+val*mask
def draw_tile(kind,chart,tx,ty,size):
 lo,hi=bounds[kind]; axes=(0,1) if chart<2 else ((2,1) if chart<4 else (0,2))
 coord=(np.arange(size,dtype=np.float32)-PAD)/(size-1-2*PAD)
 coord=np.clip(coord,0,1)
 U,V=np.meshgrid(coord,1-coord)
 # Tiling layout maps bind-pose projected dimensions with safe padded edges.
 x=lo[axes[0]]+(hi[axes[0]]-lo[axes[0]])*U
 y=lo[axes[1]]+(hi[axes[1]]-lo[axes[1]])*V
 py,px=np.indices((size,size))
 # Two crossed threads and fine noise. Always neutral enough to preserve
 # the existing per-vertex coat/pants/boot palette. Weave normal is subtle.
 weave=(np.sin((px+py)*2*np.pi/5)*.5+np.cos((px-py)*2*np.pi/7)*.5)
 noise=rng.normal(0,.018,(size,size)).astype(np.float32)
 a=np.repeat(np.clip(.965+.018*weave+noise,.88,1)[:,:,None],3,axis=2)
 h=(weave*.22+noise*.55).astype(np.float32);r=np.full((size,size),.82,np.float32);m=np.full_like(r,.015)
 if kind==0:
  if chart<4:
   # Lower leg leather boots & sole abrasion: an actual rest-space region.
   boot=1-smooth(.13,.18,y)
   sole=1-smooth(.029,.048,y)
   blend(a,boot,[.83,.85,.83]);blend(r,boot,.62);blend(a,sole,[.53,.55,.55]);blend(r,sole,.92)
   boot_trim=line(y,.103,.005,.006)*boot
   blend(a,boot_trim,[.60,.65,.64]);h+=boot_trim*.4
   # Narrow tailored cuff and double stitch; no false anatomy.
   hem=line(y,.975,.005,.006)
   blend(a,hem,[.61,.64,.61]);h+=hem*.4
   knee=gate(y,.43,.63,.025)
   if chart<2:
    knee*=gate(np.abs(x),.085,.255,.03)
   else:knee*=gate(x,-.135,.065,.025)
   blend(a,knee*.7,[.75,.79,.76]);blend(r,knee,.74)
   knee_border=(line(y,.45,.003,.005)+line(y,.61,.003,.005))*knee
   blend(a,knee_border,[.60,.66,.65]);h+=knee_border*.32
  if chart==1: # FRONT: field zipper, two useful pockets, load-bearing straps
   center=line(x,0,.009,.007)*gate(y,1.004,1.382,.009)
   blend(a,center,[.34,.38,.37]);blend(r,center,.62);h+=center*.46
   teeth=center*(.5+.5*np.cos(y*1200.))
   blend(a,teeth*.67,[.75,.78,.72])
   for sx in [-1,1]:
    # Strap visible on anterior chest; tapered towards the shoulder.
    centerx=sx*(.099+.025*smooth(1.08,1.28,y))
    strap=line(x,centerx,.011,.010)*gate(y,1.045,1.275,.029)
    blend(a,strap,[.51,.55,.52]);blend(r,strap,.66);h+=strap*.18
    # Chest pocket panels visibly share the existing fabric.
    pocket=rect(x,y,sx*.16-.038,sx*.16+.038,1.135,1.225,.005)
    border=outline(x,y,sx*.16-.038,sx*.16+.038,1.135,1.225,.004)
    blend(a,pocket*.4,[.77,.78,.73]);blend(a,border,[.48,.54,.51]);h+=border*.27
    stitch=border*(.60+.40*np.cos(y*1100+x*800))
    blend(a,stitch*.75,[.84,.83,.73])
   pull=rect(x,y,-.012,.012,1.30,1.33,.005)
   blend(a,pull,[1.,.91,.70]);blend(m,pull,.25);blend(r,pull,.47);h+=pull*.6
  elif chart==0: # BACK: shoulder yoke and dark harness stitching.
   yoke=line(y,1.255,.003,.008)*gate(np.abs(x),.035,.145,.025)
   blend(a,yoke,[.72,.75,.72]);h+=yoke*.38
   for sx in [-1,1]:
    strap=line(x,sx*(.086+.014*smooth(1.065,1.28,y)),.009,.010)*gate(y,1.05,1.28,.030)
    blend(a,strap,[.65,.68,.64]);blend(r,strap,.68);h+=strap*.20
  elif chart in [2,3]:
   # Side seams, less conspicuous than front piping to avoid chart borders.
   side=line(x,-.02,.005,.007)*gate(y,.2,.905,.025)
   blend(a,side,[.65,.70,.68]);h+=side*.25
   cuff=line(y,1.10,.007,.01)*gate(x,-.32,-.15,.02)
   blend(a,cuff,[.54,.59,.57]);h+=cuff*.25
  # Fine dry weave on all charts is much subtler than seam height.
 elif kind==1:
  # Packs are water-resistant textile with reinforced leather edges.
  r[:]=.69
  if chart==0: # BACK face, physically seen over player shoulder
   edge=outline(x,y,-.087,.085,1.005,1.287,.004)
   panel=rect(x,y,-.080,.080,1.055,1.281,.012)
   lower=rect(x,y,-.077,.075,1.003,1.046,.012)
   blend(a,panel*.45,[.84,.87,.82]);blend(a,edge,[.66,.69,.64]);h+=edge*.40
   blend(a,lower,[.69,.72,.67]);blend(r,lower,.58)
   # Main horizontal zipper, two thin rows with brass-colored pulls.
   zipper=line(y,1.09,.003,.006)*gate(x,-.089,.085,.005)
   blend(a,zipper,[.27,.31,.30]);h+=zipper*.5
   tooth=zipper*(.5+.5*np.cos(x*3200.))
   blend(a,tooth*.60,[.88,.89,.75]);blend(m,tooth,.10)
   pull=rect(x,y,.044,.063,1.08,1.104,.004)
   blend(a,pull,[.95,.88,.65]);blend(r,pull,.48);blend(m,pull,.23);h+=pull*.5
   # Signature Aurora crest: dark field, stylized horizon and rising rays.
   field=rect(x,y,-.052,.051,1.159,1.238,.007)
   blend(a,field,[.34,.43,.40]);h+=field*.15
   horizon=line(y,1.181,.0025,.003)*gate(x,-.037,.035,.003)
   peak=line(y,1.208-np.abs(x)*.78,.003,.003)*gate(x,-.035,.033,.0025)
   star=np.exp(-((x/.006)**2+((y-1.222)/.006)**2)*2.)
   glyph=np.clip(horizon+peak+star,0,1)*field
   blend(a,glyph,[1.,.97,.80]);h+=glyph*.18
   # Visible doubled vertical stitch rows along corners.
   for col in [-.069,.067]:
    stripe=line(x,col,.003,.0025)*gate(y,1.02,1.27,.012)
    blend(a,stripe*(.5+.5*np.cos(y*1400)),[.93,.91,.82]);h+=stripe*.16
  elif chart in [2,3]:
   border=outline(x,y,.089,.185,.96,1.315,.004)
   blend(a,border,[.74,.77,.71]);h+=border*.36
   strap=line(y,1.106,.012,.006)*gate(x,.09,.185,.005)
   blend(a,strap,[.62,.66,.61]);h+=strap*.20
  else:
   hem=line(y,float((lo[axes[1]]+hi[axes[1]])*.5),.004,.004)
   blend(a,hem,[.67,.70,.67]);h+=hem*.18
 # Derive tangent normal from deterministic height field. Scaled high
 # frequency fabric amplitudes to avoid excessive sparkle and aliasing.
 dy,dx=np.gradient(h);nx=-dx*.26;ny=-dy*.26
 N=np.stack([nx,ny,np.ones_like(nx)],axis=2);N/=np.maximum(np.linalg.norm(N,axis=2,keepdims=True),1e-6)
 # Store padded tile; map sample never crosses tile boundaries at base mip.
 sl=np.s_[ty:ty+size,tx:tx+size]
 albedo[sl]=a;height[sl]=h;rough[sl]=r;metal[sl]=m
 normals[sl]=N
normals=np.zeros((H,W,3),np.float32);normals[:,:,2]=1
for j in range(6):
 draw_tile(0,j,(j%3)*256,(j//3)*256,256)
 draw_tile(1,j,768+(j%2)*128,(j//2)*128,128)
# Encode RGB maps. ORM in glTF-compatible channels, AO neutral; seams are
# authored base color/normal, no extra occlusion pass or data capture.
Image.fromarray(np.round(np.clip(albedo,0,1)*255).astype(np.uint8)).save(ROOT/'atlas-v72-color.png',optimize=True)
Image.fromarray(np.round(np.clip(normals*.5+.5,0,1)*255).astype(np.uint8)).save(ROOT/'atlas-v72-normal.png',optimize=True)
orm=np.stack([np.ones_like(rough),rough,metal],axis=2)
Image.fromarray(np.round(np.clip(orm,0,1)*255).astype(np.uint8)).save(ROOT/'atlas-v72-orm.png',optimize=True)
for p in sorted(ROOT.glob('*.png')):print(p.name,p.stat().st_size,hashlib.sha256(p.read_bytes()).hexdigest())
