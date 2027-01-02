#!/usr/bin/env python3
"""Original Aurora medical service material, authored offline on the existing weighted rig."""
from pathlib import Path
import numpy as np
from PIL import Image
import hashlib
ROOT=Path(__file__).resolve().parents[1]/'assets/nara';ROOT.mkdir(exist_ok=True)
W,H=1024,512;PAD=5;rng=np.random.default_rng(760433)
albedo=np.ones((H,W,3),np.float32)*.96;rough=np.ones((H,W),np.float32)*.8;metal=np.zeros_like(rough);normals=np.zeros((H,W,3),np.float32);normals[:,:,2]=1
bounds=[((-.535,0.,-.350),(.535,1.470,.140)),((-.139,1.410,-.153),(.128,1.755,.145)),((-.131,.989,.081),(.128,1.340,.218))]
def smooth(a,b,v):
 t=np.clip((v-a)/(b-a),0,1);return t*t*(3-2*t)
def line(x,o,w,f):return 1-smooth(w,w+f,np.abs(x-o))
def gate(x,l,r,f=.005):return smooth(l-f,l+f,x)*(1-smooth(r-f,r+f,x))
def rect(x,y,l,r,b,t,f=.005):return gate(x,l,r,f)*gate(y,b,t,f)
def outline(x,y,l,r,b,t,w=.006):return np.clip(rect(x,y,l,r,b,t,w)-rect(x,y,l+w*2,r-w*2,b+w*2,t-w*2,w),0,1)
def blend(field,mask,val):
 if field.ndim==3:field[:]=field*(1-mask[:,:,None])+np.asarray(val,dtype=np.float32)*mask[:,:,None]
 else:field[:]=field*(1-mask)+val*mask
def draw(kind,k,tx,ty,size):
 lo,hi=bounds[kind];axes=(0,1) if k<2 else ((2,1) if k<4 else (0,2))
 coord=np.clip((np.arange(size,dtype=np.float32)-PAD)/(size-1-2*PAD),0,1);U,V=np.meshgrid(coord,1-coord)
 x=lo[axes[0]]+(hi[axes[0]]-lo[axes[0]])*U;y=lo[axes[1]]+(hi[axes[1]]-lo[axes[1]])*V
 py,px=np.indices((size,size));noise=rng.normal(0,.009,(size,size)).astype(np.float32);weave=np.sin((px+py)*np.pi*.45)*np.cos((px-py)*np.pi*.5)
 a=np.repeat(np.clip(.98+noise+.012*weave,.91,1)[:,:,None],3,axis=2);h=(weave*.12+noise*.5).astype(np.float32);r=np.full((size,size),.84,np.float32);m=np.zeros_like(r)
 if kind==0:
  if k<4:
   boot=1-smooth(.13,.18,y);sole=1-smooth(.033,.055,y)
   blend(a,boot,[.88,.9,.88]);blend(a,sole,[.46,.48,.49]);blend(r,boot,.65)
   for yy in [.087,.115]:
    welt=line(y,yy,.004,.005)*boot;blend(a,welt,[.56,.60,.59]);h+=welt*.28
   # Functional seam in trousers: muted, not a combat knee pad.
   hem=line(y,.945,.005,.008);blend(a,hem,[.65,.69,.66]);h+=hem*.18
  if k==1:
   placket=line(x,0,.009,.006)*gate(y,1.00,1.385,.009);blend(a,placket,[.38,.45,.43]);h+=placket*.55;blend(r,placket,.62)
   teeth=placket*(.5+.5*np.cos(y*900));blend(a,teeth*.62,[.90,.92,.83])
   # Pocket seams, service band and a distinct diamond/heartbeat emblem rather than a protected red cross.
   for cx in [-.122,.125]:
    patch=rect(x,y,cx-.047,cx+.047,1.08,1.215,.008);border=outline(x,y,cx-.047,cx+.047,1.08,1.215,.004)
    blend(a,patch*.35,[.79,.91,.89]);blend(a,border,[.50,.64,.61]);h+=border*.32
    flap=line(y,1.187,.006,.006)*gate(x,cx-.045,cx+.045,.006);blend(a,flap,[.46,.54,.52]);h+=flap*.35
   badge=rect(x,y,.043,.128,1.218,1.29,.006);blend(a,badge,[.80,.88,.81]);blend(r,badge,.58);h+=badge*.12
   diamond=line(np.abs(x-.085)+np.abs(y-1.254),.022,.0025,.004)*badge
   pulse=line(y,1.254+.013*np.sin((x-.085)*85),.0025,.004)*gate(x,.067,.103,.003)*badge
   glyph=np.clip(diamond+pulse,0,1);blend(a,glyph,[.23,.31,.28]);h+=glyph*.15
   # Gold zipper pull is authored through the existing cloth tint, no extra mesh.
   pull=rect(x,y,-.014,.014,1.30,1.336,.004);blend(a,pull,[.98,.94,.78]);blend(r,pull,.44);blend(m,pull,.19);h+=pull*.42
  if k==0:
   panel=rect(x,y,-.144,.144,1.19,1.328,.02);blend(a,panel*.28,[.77,.86,.83])
   seam=line(y,1.266,.004,.007)*gate(abs(x),.025,.18,.02);blend(a,seam,[.7,.78,.75]);h+=seam*.25
  if k in [2,3]:
   seam=line(x,-.018,.004,.008)*gate(y,.22,.92,.03);blend(a,seam,[.62,.69,.66]);h+=seam*.3
   cuff=line(y,1.114,.009,.008)*gate(x,-.24,-.05,.018);blend(a,cuff,[.59,.66,.63]);h+=cuff*.28
 elif kind==1:
  # Restrained face detail: preserve actual modeled eyes, iris, lips and hair vertex paint.
  a[:]=np.repeat(np.clip(.993+noise*.35,.97,1)[:,:,None],3,axis=2);h[:]=noise*.25;r[:]=.62
  if k<4:
   hair=smooth(1.635,1.69,y); strands=.5+.5*np.sin(x*390+y*60);blend(a,hair*strands*.22,[.78,.82,.83]);h+=hair*strands*.095;blend(r,hair,.76)
  if k==1:
   # Cheek warmth stays close to the existing skin hue. Eye geometry remains unmodified.
   cheeks=np.exp(-((np.abs(x)-.064)/.032)**2-((y-1.553)/.022)**2)*.42
   blend(a,cheeks,[1.,.94,.91])
   # Gentle brow crease only above the existing eye bounds.
   brow=line(y,1.614+.009*np.cos((np.abs(x)-.043)*50),.0025,.003)*gate(np.abs(x),.025,.067,.006)
   blend(a,brow*.34,[.81,.76,.69]);h+=brow*.035
   eyes=rect(x,y,-.068,.058,1.58,1.603,.006);blend(r,eyes,.42)
 elif kind==2:
  r[:]=.67
  if k==0:
   outer=outline(x,y,-.099,.097,1.017,1.313,.004);panel=rect(x,y,-.087,.085,1.064,1.278,.009)
   blend(a,outer,[.53,.66,.62]);h+=outer*.5;blend(a,panel*.25,[.70,.84,.81])
   # Panel seams and functional two pull-tabs.
   for yy in [1.078,1.246]:
    zipr=line(y,yy,.005,.005)*gate(x,-.087,.085,.005);blend(a,zipr,[.26,.37,.33]);h+=zipr*.43;blend(r,zipr,.56)
    tooth=zipr*(.5+.5*np.cos(x*1400));blend(a,tooth*.65,[.92,.94,.83])
   for xx in [-.06,.057]:
    strap=rect(x,y,xx-.011,xx+.011,1.035,1.293,.005);blend(a,strap,[.54,.65,.61]);h+=strap*.19
   field=rect(x,y,-.034,.032,1.139,1.209,.006);blend(a,field,[.92,.96,.88]);h+=field*.16
   diamond=line(abs(x)+abs(y-1.174),.023,.003,.004)*field;beat=line(y,1.174+.010*np.sin(x*170),.002,.003)*gate(x,-.019,.019,.003)*field
   blend(a,np.clip(diamond+beat,0,1),[.19,.33,.28])
  if k in [2,3]:
   seam=line(y,1.112,.004,.005)*gate(x,.09,.21,.006);blend(a,seam,[.45,.55,.52]);h+=seam*.34
 dy,dx=np.gradient(h);N=np.stack([-dx*.29,-dy*.29,np.ones_like(dx)],2);N/=np.maximum(np.linalg.norm(N,axis=2,keepdims=True),1e-6)
 sl=np.s_[ty:ty+size,tx:tx+size];albedo[sl]=a;rough[sl]=r;metal[sl]=m;normals[sl]=N
for kind,(bx,by,size) in enumerate([(0,0,192),(576,0,128),(576,256,96)]):
 for k in range(6):draw(kind,k,bx+k%3*size,by+k//3*size,size)
for name,data in [('color',albedo),('normal',normals*.5+.5),('orm',np.stack([np.ones_like(rough),rough,metal],2))]:
 p=ROOT/f'atlas-medical-{name}.png';Image.fromarray(np.rint(np.clip(data,0,1)*255).astype(np.uint8)).save(p,optimize=True);print(p.name,p.stat().st_size,hashlib.sha256(p.read_bytes()).hexdigest())
