"""Offline Blender model study, only Nara's existing credited local hero-derived head.
No outside models, photographs, textures, or real likeness. High profile only candidate.
"""
import bpy, sys, struct, json, hashlib, collections, pathlib
import numpy as np
from mathutils import Vector
args=sys.argv[sys.argv.index('--')+1:]
src=pathlib.Path(args[0]);out=pathlib.Path(args[1]);out.mkdir(exist_ok=True)
raw=src.read_bytes();assert hashlib.sha256(raw).hexdigest()=='c0b148f498e3e587bc5eb56234b0144457c28264aa3e2cfef2b4c4d41841c50b'
n=struct.unpack_from('<I',raw,12)[0];d=json.loads(raw[20:20+n]);data=raw[28+n:]
def arr(i):
 a=d['accessors'][i];v=d['bufferViews'][a['bufferView']];k={'VEC3':3,'VEC4':4,'SCALAR':1,'VEC2':2}[a['type']]
 return np.ndarray((a['count'],k),dtype={5126:'<f4',5123:'<u2',5125:'<u4',5121:'u1'}[a['componentType']],buffer=data,offset=v.get('byteOffset',0)+a.get('byteOffset',0)).copy()
pr=d['meshes'][1]['primitives'][0];attrs=pr['attributes'];P=arr(attrs['POSITION']).astype(float);N=arr(attrs['NORMAL']).astype(float);C=arr(attrs['COLOR_0']).astype(float);I=arr(pr['indices']).reshape(-1,3)
J=arr(attrs['JOINTS_0']);W=arr(attrs['WEIGHTS_0']);assert len(I)==788 and np.all(J[W>0]==6) and np.all(W[W>0]==1)
# Find independent anatomical mesh components; round only for topology, not authored positions.
U,inv=np.unique(np.round(P,5),axis=0,return_inverse=True);graph=collections.defaultdict(set)
for t in inv[I]:
 for i in t:graph[int(i)].update(map(int,t))
groups=[];seen=set()
for i in graph:
 if i in seen:continue
 stack=[i];g=set()
 while stack:
  p=stack.pop()
  if p in g:continue
  g.add(p);stack.extend(graph[p]-g)
 seen|=g;tri=np.flatnonzero(np.isin(inv[I[:,0]],list(g)));groups.append((len(tri),g,tri))
groups.sort(key=lambda x:-x[0]);assert groups[0][0]==416 and groups[1][0]==144

def norm(x):return x/max(1e-12,np.linalg.norm(x))
def gauss(x):return np.exp(-x*x)
def smooth(a,b,x):
 t=np.clip((x-a)/(b-a),0,1);return t*t*(3-2*t)
def face_form(p):
 x,y,z=p; cx=x+.004;fr=smooth(-.04,-.095,z)*smooth(1.465,1.50,y)*(1-smooth(1.655,1.70,y))
 # Subtle smaller lower cheeks, chin projection, nose bridge and brow shape.
 lower=gauss((y-1.535)/.055)
 px=cx*(1-.055*lower*fr)-.004
 py=y-.0020*fr*gauss(cx/.05)*gauss((y-1.52)/.045)
 pz=z+fr*(.0045*gauss((abs(cx)-.077)/.045)*gauss((y-1.555)/.045)-.0030*gauss(cx/.027)*gauss((y-1.57)/.035)-.0028*gauss(cx/.048)*gauss((y-1.507)/.024)-.0015*gauss(cx/.030)*gauss((y-1.509)/.009)+.0015*gauss((abs(cx)-.045)/.024)*gauss((y-1.594)/.022))
 return np.array([px,py,pz])
def hair_form(p):
 x,y,z=p;center=np.array([-.004,1.626,.006]); v=p-center; q=p.copy()
 # Subtle shaped sweep with raised crown strands, not hair-card spikes.
 crest=smooth(1.625,1.70,y);angle=np.arctan2(v[2],v[0])
 ridge=(.5+.5*np.cos(angle*14+(y-1.63)*16))**2
 q+=norm(v)*crest*(.0018*ridge-.0003)
 q[1]+=crest*.0012*np.sin(angle*3)
 return q
def pin_skin(p):
 x,y,z=p
 neck=smooth(1.472,1.514,y)
 # Lock geometry under the separate eye and mouth contours; attachments
 # subsequently conform to the exact new surface. Preserve most face profile.
 eye=gauss((abs(x+.004)-.045)/.036)*gauss((y-1.59)/.028)*(1-smooth(-.115,-.065,z))
 lip=gauss((x+.004)/.045)*gauss((y-1.507)/.020)*(1-smooth(-.115,-.065,z))
 nose=gauss((x+.004)/.027)*gauss((y-1.565)/.035)*(1-smooth(-.11,-.075,z))
 return neck*(1-.82*max(eye,lip,nose))
def pin_hair(p):return smooth(1.58,1.675,p[1])
def group_data(group):
 _,verts,tris=group; ids=sorted(verts);mp={old:i for i,old in enumerate(ids)}
 vp=[];vc=[];vn=[]
 for q in ids:
  ii=np.flatnonzero(inv==q); vp.append(P[ii[0]].copy());vc.append(C[ii].mean(0));vn.append(norm(N[ii].mean(0)))
 f=np.array([[mp[int(v)] for v in inv[I[t]]] for t in tris])
 return np.array(vp),np.array(vc),np.array(vn),f

def smooth_mesh(v,f,fallback):
 vn=np.zeros_like(v)
 for t in f:
  a,b,c=v[t];normal=np.cross(b-a,c-a)
  if np.dot(normal,np.sum(fallback[t],axis=0))<0:normal=-normal
  for j in t:vn[j]+=normal
 return np.array([norm(n) if np.linalg.norm(n)>1e-9 else fallback[i] for i,n in enumerate(vn)])

def subdiv(group,kind):
 v,c,n,f=group_data(group);edge_to_faces=collections.defaultdict(list);nbr=collections.defaultdict(set)
 for a,b,cc in f:
  for x,y,z in [(a,b,cc),(b,cc,a),(cc,a,b)]:
   edge_to_faces[tuple(sorted([int(x),int(y)]))].append(int(z));nbr[int(x)].add(int(y));nbr[int(y)].add(int(x))
 boundary={i for edge,opp in edge_to_faces.items() if len(opp)==1 for i in edge}
 pin=pin_skin if kind=='skin' else pin_hair;shape=face_form if kind=='skin' else hair_form
 vv=[];cc=[];nn=[]
 for i,p in enumerate(v):
  # Keep boundary vertices exact, including neck seam; sufficient curvature
  # subdivision at crown and lower cheek without shifting attached geometry.
  strength=0. if i in boundary else pin(p)*(.70 if kind=='skin' else .68)
  neigh=np.array([v[j] for j in sorted(nbr[i])]);val=len(neigh);beta=3/(8*val) if val>3 else 3/16
  loop=(1-val*beta)*p+beta*neigh.sum(0)
  q=p+(loop-p)*strength
  q=shape(q) if i not in boundary or kind=='skin' and p[1]>1.472 else q
  if kind=='skin' and p[1]<=1.472:q=p.copy()
  vv.append(q);cc.append(c[i]);nn.append(n[i])
 mids={}
 for (a,b),op in sorted(edge_to_faces.items()):
  p=(v[a]+v[b])*.5;loop=p.copy()
  if len(op)==2:loop=.375*(v[a]+v[b])+.125*(v[op[0]]+v[op[1]])
  strength=0. if len(op)!=2 else pin(p)*(.85 if kind=='skin' else .78)
  q=p+(loop-p)*strength
  if len(op)==2 or kind=='skin' and p[1]>1.472:q=shape(q)
  if kind=='skin' and p[1]<=1.472:q=p.copy()
  mids[(a,b)]=len(vv);vv.append(q);cc.append((c[a]+c[b])*.5);nn.append(norm(n[a]+n[b]))
 ff=[]
 def edge(a,b):return mids[tuple(sorted([int(a),int(b)]))]
 for a,b,c0 in f:
  ab=edge(a,b);bc=edge(b,c0);ca=edge(c0,a);ff.extend([(a,ab,ca),(ab,b,bc),(ca,bc,c0),(ab,bc,ca)])
 vv=np.array(vv);cc=np.array(cc);nn=np.array(nn);ff=np.array(ff);computed=smooth_mesh(vv,ff,nn)
 # Blend original anatomical normals with smoothed refined shape; preserve
 # exact source normal directions in neck band.
 for i,p in enumerate(vv):
  if kind=='skin':
   t=smooth(1.472,1.511,p[1]);computed[i]=norm(nn[i]*(1-t)+computed[i]*t)
   x,y,z=p;f0=(1-smooth(-.12,-.045,z))*smooth(1.48,1.54,y)
   cheek=gauss((abs(x+.004)-.073)/.039)*gauss((y-1.553)/.026)*f0*.46
   brow=gauss((y-1.62)/.025)*gauss((abs(x+.004)-.05)/.04)*f0*.12
   nostril=gauss((abs(x+.004)-.013)/.011)*gauss((y-1.551)/.009)*gauss((z+.135)/.020)*.12
   cc[i]*=np.array([1.+.035*cheek-.10*nostril,1.-.046*cheek-.015*brow-.34*nostril,1.-.072*cheek-.045*brow-.38*nostril])
  else:
   x,y,z=p;ang=np.arctan2(z-.006,x+.004);t=smooth(1.61,1.73,y)
   strand=(.5+.5*np.cos(ang*14+(y-1.63)*16))**2
   cc[i]*=(1+.18*strand*t)
 return vv,np.clip(cc,0,1),computed,ff,(v,f),len(boundary)

# Front skin projection for authentic attachments. Preserve each original
# feature vertex's signed local depth relative to underlying head, while
# following refined surface. No free-floating facial decorative geometry.
def front_depth(v,f,x,y):
 aa=v[f[:,0]];bb=v[f[:,1]];cc=v[f[:,2]]
 den=(bb[:,1]-cc[:,1])*(aa[:,0]-cc[:,0])+(cc[:,0]-bb[:,0])*(aa[:,1]-cc[:,1])
 good=abs(den)>1.e-11
 k0=np.zeros(len(f));k1=k0.copy()
 k0[good]=((bb[good,1]-cc[good,1])*(x-cc[good,0])+(cc[good,0]-bb[good,0])*(y-cc[good,1]))/den[good]
 k1[good]=((cc[good,1]-aa[good,1])*(x-cc[good,0])+(aa[good,0]-cc[good,0])*(y-cc[good,1]))/den[good]
 k2=1-k0-k1;good &= (k0>=-1.e-5)&(k1>=-1.e-5)&(k2>=-1.e-5)
 if not np.any(good):return None
 return float(np.min((k0*aa[:,2]+k1*bb[:,2]+k2*cc[:,2])[good]))
skin=subdiv(groups[0],'skin');hair=subdiv(groups[1],'hair')
parts=[skin[:4],hair[:4]];before_v,before_f=skin[4];after_v,after_f=skin[0],skin[3]
stats={'feature_midpoint_probes':0,'worst_feature_midpoint_gap':0.,'feature_midpoint_clips':0,'original_triangles':788,'skin':1664,'hair':576,'neck_locked_source_vertices':int(np.count_nonzero(before_v[:,1]<=1.472)),'attachment_probes':0,'max_attachment_delta':0.,'missing_probes':0,'max_attachment_shift':0.,'max_old_face_gap':0.,'max_new_face_gap':0.,'worst_attachment_gap_reduction':0.,'ear_probes':0,'ear_missing':0,'max_ear_gap':0.,'max_ear_in_plane_shift':0.}
# Smooth outer pinna body gently, preserving first attachment edge and
# an inner concha curve; project inner ear to actual outer ear surface.
ear_surfaces={}
def project_feature(x,y,depth):
 z=front_depth(after_v,after_f,x,y)
 if z is None:raise ValueError(f'feature outside refined surface {x} {y}')
 return np.array([x,y,z-depth])
def feature_normal(x,y,z):
 # Numerical derivative of the real refined skin support.
 dx=.00025;dy=.00025
 lx=front_depth(after_v,after_f,x-dx,y);rx=front_depth(after_v,after_f,x+dx,y);ly=front_depth(after_v,after_f,x,y-dy);ry=front_depth(after_v,after_f,x,y+dy)
 if None in [lx,rx,ly,ry]:return np.array([0,0,-1.])
 return norm(np.array([(rx-lx)/(2*dx),(ry-ly)/(2*dy),-1.]))
def feature_probe(v,f,kind):
 # Sample true interior and edge positions, not just authored corners.
 # If a chord crosses skin, pull the feature onto the visible side by
 # a bounded correction. Actual lip/eye/brow patches stay attached.
 minimum=float('inf');maximum=0.
 for t in f:
  for bary in ((1/3,1/3,1/3),(.5,.5,0),(.5,0,.5),(0,.5,.5)):
   p=np.array(bary)@v[t];skin_z=front_depth(after_v,after_f,p[0],p[1])
   if skin_z is None:raise ValueError('feature probe outside support')
   depth=skin_z-p[2];minimum=min(minimum,depth);maximum=max(maximum,depth)
 # Conform linear triangles without protruding excessively.
 shift=max(0.,.00040-minimum);v[:,2]-=shift
 for t in f:
  for bary in ((1/3,1/3,1/3),(.5,.5,0),(.5,0,.5),(0,.5,.5)):
   p=np.array(bary)@v[t];depth=front_depth(after_v,after_f,p[0],p[1])-p[2]
   stats['feature_midpoint_probes']+=1;stats['worst_feature_midpoint_gap']=max(stats['worst_feature_midpoint_gap'],depth)
   if depth<-.0001:stats['feature_midpoint_clips']+=1
 return v
def eye_mesh(v,c,pos,avg):
 # 10-segment curved eyelid/sclera/iris/pupil fans, based only on original
 # feature centers and extents; no extra sphere or detached eyeball.
 center=v.mean(0);rx=(np.max(v[:,0])-np.min(v[:,0]))*.50;ry=(np.max(v[:,1])-np.min(v[:,1]))*.50
 is_iris=avg[1]>avg[0]*1.13 and avg[1]>avg[2]*1.04;is_pupil=avg[0]<.15;is_sclera=avg[0]>.7 and avg[1]>.7
 if is_pupil:depth=.00335;col=avg*.93
 elif is_iris:depth=.0028;col=avg*np.array([.82,.93,.86])
 elif is_sclera:depth=.00215;col=avg*np.array([.95,.96,.96])
 else:depth=.00155;col=avg*np.array([.93,.90,.88])
 cy=1.591+(center[1]-1.591)*.88;cx=center[0]
 vv=[project_feature(cx,cy,depth+.00010)];colors=[col]
 for j in range(10):
  ang=2*np.pi*j/10;xx=cx+rx*np.cos(ang);yy=cy+ry*np.sin(ang)*(.91 if is_iris or is_pupil else .84+.10*abs(np.cos(ang)))
  vv.append(project_feature(xx,yy,depth))
  colors.append(col*(.77 if is_iris else (.92 if is_sclera else .96)))
 ff=np.array([(0,1+(j+1)%10,1+j) for j in range(10)]) # outward -Z
 vv=feature_probe(np.array(vv),ff,'eye')
 nn=np.array([feature_normal(*p) for p in vv]);return vv,np.array(colors),nn,ff
def eyebrow_mesh(v,c,pos,avg):
 l,r=v[:,0].min(),v[:,0].max();cx=(l+r)*.5; vv=[];colors=[]
 # 8 sections tapering ends; warm original brow, arched gently over socket.
 for j in range(9):
  t=j/8;xx=l+(r-l)*t;cy=1.616+.0033*np.sin(np.pi*t)-.0009*(t-.5)
  thickness=.00050+.0022*(np.sin(np.pi*t)**.65)
  for side in [-1,1]:
   yy=cy+side*thickness;vv.append(project_feature(xx,yy,.0017))
   colors.append(avg*np.array([.74,.66,.63])*(1.10 if j in [0,8] else 1.0))
 ff=[]
 for j in range(8):
  a=2*j;b=a+2;ff.extend([(a,a+1,b),(a+1,b+1,b)])
 ff=np.array(ff);vv=feature_probe(np.array(vv),ff,'brow');nn=np.array([feature_normal(*p) for p in vv])
 return vv,np.array(colors),nn,ff

def ear_depth(v,f,y,z,side):
 working=np.stack([v[:,1],v[:,2],-side*v[:,0]],axis=1)
 answer=front_depth(working,f,y,z)
 return -side*answer if answer is not None else None
def lip_mesh(v,c):
 l,r=v[:,0].min()+.001,v[:,0].max()-.001
 vv=[];colors=[];avg=c.mean(0)
 for row in range(4):
  for j in range(6):
   t=j/5;xx=l+(r-l)*t;shape=np.sin(np.pi*t)**.8
   bow=.00125*np.sin(np.pi*t*2)**2*shape
   if row==0:yy=1.5082+(.00055+.0032*shape)+bow;col=avg*np.array([1.06,.92,.94]);depth=.00135
   elif row==1:yy=1.5082+.00042+.0006*shape;col=avg*np.array([.82,.69,.76]);depth=.00175
   elif row==2:yy=1.5082-.00042-.0004*shape;col=avg*np.array([.79,.66,.71]);depth=.00178
   else:yy=1.5082-(.00055+.0041*shape);col=avg*np.array([1.07,.94,.97]);depth=.00142
   vv.append(project_feature(xx,yy,depth));colors.append(col)
 ff=[]
 for row in range(3):
  for j in range(5):
   a=row*6+j;b=a+6;ff.extend([(a,a+1,b),(a+1,b+1,b)])
 ff=np.array(ff);vv=feature_probe(np.array(vv),ff,'lip');nn=np.array([feature_normal(*p) for p in vv])
 return vv,np.array(colors),nn,ff
for group in groups[2:]:
 if group[0]!=28:continue
 v,c,n,f=group_data(group);side=1 if v.mean(0)[0]>0 else -1
 adj=collections.defaultdict(set)
 for t in f:
  for i in t:adj[int(i)].update(int(k) for k in t if k!=i)
 q=v.copy();center=v.mean(0)
 for i,pp in enumerate(v):
  # preserve inner attachment to cheek, smooth outer cartilage only.
  k=smooth(.004,.026,side*(pp[0]-center[0])+.013)
  q[i]=pp+(np.mean([v[j] for j in sorted(adj[i])],axis=0)-pp)*.24*k
  q[i,1]=center[1]+(q[i,1]-center[1])*.97
 ear_surfaces[side]=(q,f)
for group in groups[2:]:
 v,c,n,f=group_data(group);avg=c.mean(0);pos=v.mean(0);new=v.copy();colors=c.copy();newn=n.copy()
 is_eye=(1.575<pos[1]<1.605 and pos[2]<-.085);is_brow=(1.61<pos[1]<1.64 and pos[2]<-.085)
 if (is_eye and group[0]==8) or (is_brow and group[0]==14) or group[0]==30:
  for pp in v:
   zz=front_depth(before_v,before_f,pp[0],pp[1]);assert zz is not None
   stats['attachment_probes']+=1;stats['max_old_face_gap']=max(stats['max_old_face_gap'],abs(pp[2]-zz))
  part=eye_mesh(v,c,pos,avg) if is_eye else (eyebrow_mesh(v,c,pos,avg) if is_brow else lip_mesh(v,c))
  for pp in part[0]:
   zz=front_depth(after_v,after_f,pp[0],pp[1]);assert zz is not None
   stats['max_new_face_gap']=max(stats['max_new_face_gap'],abs(pp[2]-zz))
  parts.append(part);continue
 for i,p in enumerate(v):
  q=face_form(p)
  # Eyes: slightly almond-shaped, consistent transformation for sclera,
  # iris, pupil and rims, avoiding separate feature scale offsets.
  eye=(1.575<pos[1]<1.605 and pos[2]<-.085)
  lip=(group[0]==30);brow=(1.61<pos[1]<1.64 and pos[2]<-.085)
  if eye:
   cx=-.046 if pos[0]<0 else .037
   almond=.79+.16*max(0.,1-abs(q[0]-cx)/.017)
   q[1]=1.591+(q[1]-1.591)*almond
   # warm iris rim and slightly richer original green iris; keep pupil/glint
   if avg[1]>avg[0]*1.13 and avg[1]>avg[2]*1.04:colors[i]*=[.83,.92,.87]
   elif avg[0]>.70 and avg[1]>.70:colors[i]*=[.95,.96,.96]
  if lip:
   q[1]=1.507+(q[1]-1.507)*.84+.0012*gauss((q[0]+.004)/.010)
   colors[i]*=[1.04,.83,.87] if q[1]>1.508 else [1.07,.91,.94]
  if brow:
   cx=-.046 if pos[0]<0 else .037
   q[1]=1.616+(q[1]-1.616)*.82+.0020*gauss((q[0]-cx)/.015)
   colors[i]*=[.74,.66,.63]
  if eye or lip or brow:
   zb=front_depth(before_v,before_f,p[0],p[1]);za=front_depth(after_v,after_f,q[0],q[1])
   if zb is None or za is None:stats['missing_probes']+=1
   else:
    gap=p[2]-zb
    # Old literal feature overlays floated 6–21mm from underlying skin. Move
    # them into the same surface-contact band, preserving layer order.
    if eye:
     if pos[2]<-.108 and avg[0]>.80:target=-.0037 # original small highlight
     elif avg[0]<.15:target=-.00335
     elif avg[1]>avg[0]*1.13 and avg[1]>avg[2]*1.04:target=-.0028
     elif avg[0]>.70 and avg[1]>.70:target=-.00215
     else:target=-.00155
     target+=np.clip(gap+0.006,-.005,.002)*.035
    elif lip:target=-.00135-.00035*gauss((q[0]+.004)/.018)
    else:target=-.00095
    q[2]=za+target
    stats['attachment_probes']+=1;stats['max_attachment_delta']=max(stats['max_attachment_delta'],abs((q[2]-za)-target));stats['max_attachment_shift']=max(stats['max_attachment_shift'],float(abs(q[2]-p[2])))
    stats['max_old_face_gap']=max(stats['max_old_face_gap'],abs(gap));stats['max_new_face_gap']=max(stats['max_new_face_gap'],abs(target))
  if group[0] in [28,24] and abs(pos[0])>.09:
   side=1 if pos[0]>0 else -1
   if group[0]==28:
    q=ear_surfaces[side][0][i].copy()
   else:
    ear_v,ear_f=ear_surfaces[side];initial=q.copy();ear_center=ear_v.mean(0)
    target=ear_depth(ear_v,ear_f,q[1],q[2],side)
    for attempt in range(12):
     if target is not None:break
     q[1:]=q[1:]*.88+ear_center[1:]*.12
     target=ear_depth(ear_v,ear_f,q[1],q[2],side)
    stats['max_ear_in_plane_shift']=max(stats['max_ear_in_plane_shift'],float(np.linalg.norm(q[1:]-initial[1:])))
    if target is not None:
     xs=side*v[:,0];layer=.00032+.00115*(side*p[0]-xs.min())/max(.00001,xs.max()-xs.min())
     q[0]=target+side*layer
     stats['ear_probes']+=1;stats['max_ear_gap']=max(stats['max_ear_gap'],abs(q[0]-target))
    else:stats['ear_missing']+=1
  new[i]=q
 if group[0] in [28,24] and abs(pos[0])>.09:newn=smooth_mesh(new,f,n)
 if group[0]==30 or is_eye:
  new=feature_probe(new,f,'mouth or glint')
  newn=np.array([feature_normal(*q) for q in new])
 parts.append((new,np.clip(colors,0,1),newn,f))
V=[];K=[];NO=[];F=[]
for v,c,n,f in parts:
 F.extend((f+len(V)).tolist());V.extend(v.tolist());K.extend(c.tolist());NO.extend(n.tolist())
V=np.array(V);K=np.array(K);NO=np.array(NO);F=np.array(F)
cross=np.cross(V[F[:,1]]-V[F[:,0]],V[F[:,2]]-V[F[:,0]])
area=np.linalg.norm(cross,axis=1);dot=np.sum(cross*NO[F].mean(1),axis=1)/np.maximum(area,1.e-30)
for idx in np.flatnonzero(dot<0):F[idx,1],F[idx,2]=F[idx,2],F[idx,1]
stats['winding_corrections']=int(np.sum(dot<0));stats['minimum_double_triangle_area']=float(area.min());stats['degenerate_triangles']=int(np.sum(area<1.e-10))
assert stats['degenerate_triangles']==0,stats
stats['new_triangles']=len(F);stats['new_vertices']=len(V);stats['bbox_min']=V.min(0).tolist();stats['bbox_max']=V.max(0).tolist()
# No hole at neck or changed original neck positions; preserve boundary.
for i,p in enumerate(before_v):
 if p[1]<=1.472:assert np.array_equal(after_v[i],p)
assert len(F)==2488 and stats['missing_probes']==0 and stats['ear_missing']==0 and stats['ear_probes']==28 and stats['feature_midpoint_clips']==0,stats
# Keep source glTF winding convention; Godot author reverses to native clockwise.
def create_mesh(name,v,c,n,f,translation):
 mesh=bpy.data.meshes.new(name);mesh.from_pydata(v.tolist(),[],f.tolist());mesh.update()
 ob=bpy.data.objects.new(name,mesh);bpy.context.scene.collection.objects.link(ob);ob.location=translation
 attr=mesh.color_attributes.new(name='NaraColor',type='FLOAT_COLOR',domain='POINT')
 for i,col in enumerate(c):attr.data[i].color=(*col,1.)
 for poly in mesh.polygons:poly.use_smooth=True
 try:mesh.normals_split_custom_set_from_vertices(n.tolist())
 except Exception:pass
 vg=ob.vertex_groups.new(name='head');vg.add(list(range(len(v))),1.,'REPLACE')
 ob['provenance']='Original local Nara-Medic GLB, 100% existing head bone weight; analytical close-only study.'
 mat=bpy.data.materials.new(name+' paint');mat.use_nodes=True
 nd=mat.node_tree.nodes;bs=nd.get('Principled BSDF');vertex=nd.new('ShaderNodeVertexColor');vertex.layer_name='NaraColor';mat.node_tree.links.new(vertex.outputs['Color'],bs.inputs['Base Color']);bs.inputs['Roughness'].default_value=.65;mesh.materials.append(mat)
 return ob
bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
create_mesh('Original head 788',P,C,N,I,(-.22,0,0));ob=create_mesh('Nara close study 2488',V,K,NO,F,(.22,0,0))
bpy.context.view_layer.objects.active=ob;ob.select_set(True)
bpy.ops.wm.save_as_mainfile(filepath=str(out/'Nara-head-study.blend'))
def export(path,v,c,n,f):path.write_text(json.dumps({'vertices':v.tolist(),'colors':c.tolist(),'normals':n.tolist(),'indices':f.reshape(-1).tolist()}))
export(out/'before-head.json',P,C,N,I);export(out/'after-head.json',V,K,NO,F)
(out/'HEAD-STUDY.json').write_text(json.dumps(stats,indent=2)+'\n')
print('HEAD STUDY',stats)
