"""Original player-only close head. Builds from credited local explorer GLB.
Preserves source neck/support envelope and single rigid head bind. No outside
model, texture, real likeness, or Nara redesign. Offline editable Blender file.
"""
import bpy,sys,json,struct,hashlib,collections,pathlib
import numpy as np
args=sys.argv[sys.argv.index('--')+1:]
source=pathlib.Path(args[0]);out=pathlib.Path(args[1]);out.mkdir(exist_ok=True)
raw=source.read_bytes();assert hashlib.sha256(raw).hexdigest()=="f1cf68abb0bf2d32638ffdd4f3365333d3078faf0fb592589d10da15055521bb"
n=struct.unpack_from('<I',raw,12)[0];doc=json.loads(raw[20:20+n]);bank=raw[28+n:]
def arr(k):
 a=doc['accessors'][k];v=doc['bufferViews'][a['bufferView']]
 nc={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4}[a['type']]
 return np.ndarray((a['count'],nc),dtype={5126:'<f4',5123:'<u2',5125:'<u4',5121:'u1'}[a['componentType']],buffer=bank,offset=v.get('byteOffset',0)+a.get('byteOffset',0)).copy()
pr=doc['meshes'][1]['primitives'][0];a=pr['attributes']
P=arr(a['POSITION']).astype(float);N=arr(a['NORMAL']).astype(float);C=arr(a['COLOR_0']).astype(float);I=arr(pr['indices']).reshape(-1,3)
J=arr(a['JOINTS_0']);W=arr(a['WEIGHTS_0']);assert len(I)==788 and np.all(J[W>0]==6) and np.all(W[W>0]==1)
lo=P.min(0);hi=P.max(0)
u,inv=np.unique(np.round(P,5),axis=0,return_inverse=True)
graph=collections.defaultdict(set)
for t in inv[I]:
 for i in t:graph[int(i)].update(map(int,t))
groups=[];seen=set()
for seed in graph:
 if seed in seen:continue
 stack=[seed];g=set()
 while stack:
  v=stack.pop()
  if v in g:continue
  g.add(v);stack.extend(graph[v]-g)
 seen|=g;tri=np.flatnonzero(np.isin(inv[I[:,0]],list(g)));groups.append((len(tri),g,tri))
groups.sort(key=lambda x:-x[0]);assert [g[0] for g in groups[:7]]==[416,144,30,28,28,24,24]
def norm(v):return v/max(np.linalg.norm(v),1e-12)
def ss(lo,hi,t):
 t=np.clip((t-lo)/(hi-lo),0,1);return t*t*(3-2*t)
def g(t):return np.exp(-t*t)
def group_data(group):
 _,verts,tris=group;ids=sorted(verts);m={x:i for i,x in enumerate(ids)}
 v=[];n=[];c=[]
 for id in ids:
  ids0=np.flatnonzero(inv==id);v.append(P[ids0[0]]);n.append(norm(N[ids0].mean(0)));c.append(C[ids0].mean(0))
 return np.array(v),np.array(n),np.array(c),np.array([[m[int(q)] for q in inv[I[t]]] for t in tris],int)
def smooth_norm(v,f,original):
 out=np.zeros_like(v)
 for t in f:
  nn=np.cross(v[t[1]]-v[t[0]],v[t[2]]-v[t[0]])
  if np.dot(nn,original[t].sum(0))<0:nn=-nn
  for i in t:out[i]+=nn
 return np.array([norm(n) if np.linalg.norm(n)>1e-12 else original[i] for i,n in enumerate(out)])
# Shape is distinct from medical character: short dark field haircut with a
# subtle side part, rounded crown and contour; no copied Nara hair/face mesh.
CENTER=np.array([-.006,1.624,.009])
def skin_form(p):
 x,y,z=p;xx=x+.004
 front=ss(-.04,-.105,z)*ss(1.473,1.51,y)*(1-ss(1.655,1.71,y))
 # Preserve overall recognizable face, slightly round jaw transitions,
 # stronger nasal bridge and softer cheek contours, without new silhouette.
 chin=g((y-1.514)/.041)
 px=x-(xx*.035*chin*front)
 py=y+front*(.0013*g(xx/.041)*g((y-1.503)/.018))
 pz=z+front*(.0026*g((abs(xx)-.072)/.038)*g((y-1.555)/.037)-.0036*g(xx/.019)*g((y-1.542)/.031))
 return np.clip([px,py,pz],lo,hi)
def hair_form(p):
 x,y,z=p;r=p-CENTER;angle=np.arctan2(r[2],r[0]);crest=ss(1.564,1.68,y)
 # A swept crown and asymmetric parting, no detached hair cards.
 # Ridge amplitude deliberately millimetric and within source envelope.
 sweep=.0034*np.sin(3*angle+.6+4*(y-1.62))
 strands=(.5+.5*np.cos(angle*10+18*(y-1.62)+.65*np.sin(angle)))**2
 off=crest*(sweep+.0025*strands-.001)
 q=p+norm(r)*off
 q[1]+=crest*.0026*np.sin(angle-0.6)
 return np.clip(q,lo,hi)
def refine(group,kind):
 v,n,c,f=group_data(group)
 edges=collections.defaultdict(list);nbr=collections.defaultdict(set)
 for t in f:
  for i,j,k in [(t[0],t[1],t[2]),(t[1],t[2],t[0]),(t[2],t[0],t[1])]:
   key=tuple(sorted([int(i),int(j)]));edges[key].append(int(k));nbr[int(i)].add(int(j));nbr[int(j)].add(int(i))
 boundary={i for key,op in edges.items() if len(op)==1 for i in key}
 if kind=='hair':
  selected=set(edges) # full coherent crown refinement +432 triangles
 else:
  # Select most visible edge detail without crossing fixed neck band.
  candidates=[]
  for ed,op in edges.items():
   if any(v[k,1]<=1.472 for k in ed):continue
   q=(v[ed[0]]+v[ed[1]])*.5
   weight=np.linalg.norm(v[ed[0]]-v[ed[1]])*(.65+1.2*ss(.02,-.11,q[2])+.45*ss(1.51,1.64,q[1]))
   candidates.append((float(weight),ed))
  selected={ed for _,ed in sorted(candidates,reverse=True)[:275]}
 vv=[];nn=[];cc=[]
 for i,p in enumerate(v):
  # Preserve every original neck point exactly; no deformation of boundary.
  keep=i in boundary or (kind=='skin' and p[1]<=1.472)
  q=p.copy()
  if not keep:
   qmean=np.mean(v[sorted(nbr[i])],0)
   strength=(.36*ss(1.472,1.515,p[1])*(1-.86*g((p[0]+.004)/.021)*g((p[1]-1.542)/.035)*ss(-.10,-.15,p[2])) if kind=='skin' else .41*ss(1.56,1.68,p[1]))
   q=p+(qmean-p)*strength
   q=skin_form(q) if kind=='skin' else hair_form(q)
  vv.append(q);nn.append(n[i]);cc.append(c[i])
 mids={}
 for ed in sorted(selected):
  i,j=ed;p=(v[i]+v[j])*.5;op=edges[ed]
  # Midpoints strictly on original boundary; interior smooth refinement.
  if len(op)==2 and (kind=='hair' or p[1]>1.472):
   loop=.375*(v[i]+v[j])+.125*(v[op[0]]+v[op[1]])
   strength=.68*(ss(1.472,1.515,p[1]) if kind=='skin' else ss(1.56,1.68,p[1]))
   q=p+(loop-p)*strength;q=skin_form(q) if kind=='skin' else hair_form(q)
  else:q=p
  mids[ed]=len(vv);vv.append(q);nn.append(norm(n[i]+n[j]));cc.append((c[i]+c[j])*.5)
 faces=[]
 for t in f:
  a,b,c0=map(int,t)
  # Local rotation of triangle gives a conforming red-green triangulation
  # with same cyclic winding; shared splits matched exactly, no T junctions.
  ids=[a,b,c0];mid=[mids.get(tuple(sorted([ids[k],ids[(k+1)%3]])),-1) for k in range(3)]
  count=sum(x>=0 for x in mid)
  if count==0:faces.append((a,b,c0))
  elif count==3:
   ab,bc,ca=mid;faces.extend([(a,ab,ca),(ab,b,bc),(ca,bc,c0),(ab,bc,ca)])
  elif count==1:
   k=next(k for k,x in enumerate(mid) if x>=0);x,y,z=(ids[k],ids[(k+1)%3],ids[(k+2)%3]);m=mid[k]
   faces.extend([(x,m,z),(m,y,z)])
  else:
   k=next(k for k,x in enumerate(mid) if x<0);x,y,z=(ids[k],ids[(k+1)%3],ids[(k+2)%3]);m_yz=mid[(k+1)%3];m_zx=mid[(k+2)%3]
   faces.extend([(x,y,m_yz),(x,m_yz,m_zx),(m_zx,m_yz,z)])
 vv=np.array(vv);nn=np.array(nn);cc=np.array(cc);ff=np.array(faces,int)
 sm=smooth_norm(vv,ff,nn)
 for i,q in enumerate(vv):
  x,y,z=q
  if kind=='skin':
   if y<=1.472:sm[i]=nn[i]
   else:sm[i]=norm(nn[i]*(1-ss(1.472,1.54,y))+sm[i]*ss(1.472,1.54,y))
   front=ss(.02,-.105,z)*ss(1.474,1.515,y)
   shadow=g((y-1.586)/.022)*g((abs(x+.004)-.048)/.025)*front
   cheek=g((y-1.547)/.034)*g((abs(x+.004)-.072)/.033)*front
   nostril=g((abs(x+.004)-.012)/.011)*g((y-1.529)/.010)*front*ss(-.11,-.145,z)
   cc[i]*=np.array([1+.025*cheek-.025*shadow-.22*nostril,1-.055*cheek-.09*shadow-.36*nostril,1-.079*cheek-.115*shadow-.40*nostril])
  else:
   r=q-CENTER;ang=np.arctan2(r[2],r[0]);t=ss(1.54,1.70,y)
   strand=(.5+.5*np.cos(ang*10+18*(y-1.62)+.65*np.sin(ang)))**2
   # Brown highlights follow swept locks; retain the player's original dark color.
   cc[i]=cc[i]*(.68+.68*strand*t+.10*ss(.015,.10,z))
   if i in boundary:sm[i]=nn[i]
 return vv,sm,np.clip(cc,0,1),ff,(v,f),boundary,len(selected)
def support(v,f,x,y):
 aa=v[f[:,0]];bb=v[f[:,1]];cc=v[f[:,2]]
 den=(bb[:,1]-cc[:,1])*(aa[:,0]-cc[:,0])+(cc[:,0]-bb[:,0])*(aa[:,1]-cc[:,1])
 good=abs(den)>1e-11;u=np.zeros(len(f));w=np.zeros(len(f))
 u[good]=((bb[good,1]-cc[good,1])*(x-cc[good,0])+(cc[good,0]-bb[good,0])*(y-cc[good,1]))/den[good]
 w[good]=((cc[good,1]-aa[good,1])*(x-cc[good,0])+(aa[good,0]-cc[good,0])*(y-cc[good,1]))/den[good]
 q=1-u-w;good&=(u>=-1e-6)&(w>=-1e-6)&(q>=-1e-6)
 if not good.any():return None
 return float(np.min((u*aa[:,2]+w*bb[:,2]+q*cc[:,2])[good]))
skin=refine(groups[0],"skin");hair=refine(groups[1],"hair")
parts=[skin[:4],hair[:4]]
stats={"original_triangles":788,"skin_triangles":len(skin[3]),"hair_triangles":len(hair[3]),"skin_split_edges":skin[6],"hair_split_edges":hair[6],"neck_locked":0,"feature_probes":0,"max_feature_gap":0.,"min_feature_gap":1.,"feature_clips":0,"source_bounds": [lo.tolist(),hi.tolist()]}
sv,sf=skin[0],skin[3]
# All original neck vertices untouched (even non-boundary) and original seams.
for i,p in enumerate(skin[4][0]):
 if p[1]<=1.472:
  assert np.array_equal(sv[i],p);stats["neck_locked"]+=1
old_skin_f=skin[4][1];old_skin_v=skin[4][0]
# Original outer ears/pinnae (unchanged, existing attachment); face patches
# reposition only onto actual refined triangle surface at controlled depth.
def front_feature(v,n,c,f,group_index):
 # Preserve source eye size, reduce cartoon whites slightly, soften brows.
 center=v.mean(0)
 if group_index in [9,10,11,12,13,14,15,16,17,18]:
  v[:,1]=center[1]+(v[:,1]-center[1])*.91
 if group_index in [7,8]:
  x=v[:,0];t=(x-x.min())/max(1e-7,np.ptp(x))
  v[:,1]+=.0020*np.sin(np.pi*t)
  c*=np.array([.48,.45,.42])
 if group_index==2:
  left,right=v[:,0].min()+.001,v[:,0].max()-.001
  vs=[];ns=[];cs=[];fs=[]
  base=c.mean(0)
  for row in range(4):
   for k in range(9):
    t=k/8.;shape=np.sin(np.pi*t)**.8
    x=left+(right-left)*t;cy=1.508+0.0013*(abs(t-.5)*2.)**2
    dy=[.0012+.0030*shape,.00048*shape,-.00048*shape,-.0014-.0033*shape][row]
    vs.append([x,cy+dy,0.]);ns.append([0.,0.,-1.])
    tone=[.94,.56,.52,.88][row]
    cs.append(base*np.array([1.,.86,.83])*tone)
  for r in range(3):
   for k in range(8):
    i=r*9+k;fs.extend([(i,i+9,i+10),(i,i+10,i+1)])
  v=np.array(vs);n=np.array(ns);c=np.array(cs);f=np.array(fs,int)
 # layer order (skin lip/brow, eyelid, sclera, iris, pupil, highlight)
 depth=.0014 if group_index in [2,7,8] else {9:.0012,10:.0018,11:.0023,12:.0027,13:.0012,14:.0018,15:.0023,16:.0027,17:.003,18:.003}.get(group_index,.0015)
 for i,p in enumerate(v):
  z=support(sv,sf,p[0],p[1])
  if z is None:raise ValueError('feature outside refined skin')
  lip_detail=(.0004 if group_index==2 and 9<=i<27 else 0.)
  v[i,2]=z-depth-lip_detail
  # Match actual refined skin local normal by finite differences.
  lx=support(sv,sf,p[0]-.0003,p[1]);rx=support(sv,sf,p[0]+.0003,p[1]);ly=support(sv,sf,p[0],p[1]-.0003);ry=support(sv,sf,p[0],p[1]+.0003)
  n[i]=norm(np.array([(rx-lx)/.0006,(ry-ly)/.0006,-1.])) if None not in (lx,rx,ly,ry) else np.array([0,0,-1.])
 # Source has duplicated 3D thickness vertices at identical XY on some
 # brows. Flattening to supported surface makes duplicates coincide; weld
 # only these projected duplicates and discard their zero-area side faces.
 unique={};remap=[];new_v=[];new_n=[];new_c=[]
 for i,p in enumerate(v):
  key=tuple(np.round(p,7))
  if key not in unique:
   unique[key]=len(new_v);new_v.append(p);new_n.append(n[i]);new_c.append(c[i])
  remap.append(unique[key])
 vv=np.array(new_v);nn=np.array(new_n);cc=np.array(new_c)
 ff=[];seen=set()
 for t in f:
  tri=tuple(remap[i] for i in t)
  if len(set(tri))!=3 or np.linalg.norm(np.cross(vv[tri[1]]-vv[tri[0]],vv[tri[2]]-vv[tri[0]]))<=1e-8:continue
  key=tuple(sorted(tri))
  if key in seen:continue
  seen.add(key);ff.append(tri)
 v,n,c,f=vv,nn,cc,np.array(ff,int)
 # Triangle interiors and edge midpoints: push outward only to resolve
 # local chord crossing, max allowed gap verified separately.
 gaps=[]
 for t in f:
  for bary in ((1/3,1/3,1/3),(.5,.5,0),(.5,0,.5),(0,.5,.5)):
   p=np.array(bary)@v[t];z=support(sv,sf,p[0],p[1]);assert z is not None
   gaps.append(z-p[2])
 shift=max(0,.00018-min(gaps));v[:,2]-=shift
 for t in f:
  for bary in ((1/3,1/3,1/3),(.5,.5,0),(.5,0,.5),(0,.5,.5)):
   p=np.array(bary)@v[t];gap=support(sv,sf,p[0],p[1])-p[2]
   stats['feature_probes']+=1;stats['max_feature_gap']=max(stats['max_feature_gap'],gap);stats['min_feature_gap']=min(stats['min_feature_gap'],gap)
   stats['feature_clips']+=int(gap<-.00005)
 return v,n,np.clip(c,0,1),f
for k,group in enumerate(groups[2:],2):
 v,n,c,f=group_data(group)
 parts.append(front_feature(v,n,c,f,k) if k>=7 or k==2 else (v,n,c,f))
verts=[];normals=[];colors=[];faces=[];fixes=0
for part_id,(v,n,c,f) in enumerate(parts):
 offset=len(verts)
 for t in f:
  tri=t.copy();a,b,c0=v[tri]
  area=np.linalg.norm(np.cross(b-a,c0-a));assert area>1e-8,(part_id,t,area,v[t].tolist())
  if np.dot(np.cross(b-a,c0-a),n[tri].sum(0))<0:tri=tri[[0,2,1]];fixes+=1
  faces.append([int(x)+offset for x in tri])
 verts.extend(v.tolist());normals.extend(n.tolist());colors.extend(c.tolist())
V=np.array(verts);assert len(faces)<=1988 and np.all(V>=lo-.00001) and np.all(V<=hi+.00001)
stats.update(triangles=len(faces),vertices=len(V),winding_fixes=fixes,new_bounds=[V.min(0).tolist(),V.max(0).tolist()])
assert stats['feature_clips']==0 and stats['max_feature_gap']<.006,stats
(out/'after-head.json').write_text(json.dumps({'vertices':verts,'normals':normals,'colors':colors,'indices':[i for f in faces for i in f],'stats':stats},separators=(',',':')))
(out/'stats.json').write_text(json.dumps(stats,indent=2)+'\n')
# Editable review source: original and revised meshes in engine axes, mapped
# to Blender Z-up, preserving vertex colours and rigid head weight.
bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
def obj(name,v,c,f):
 mesh=bpy.data.meshes.new(name);vv=[(p[0],p[2],p[1]) for p in v]
 # coordinate swap reverses winding
 mesh.from_pydata(vv,[],[(int(x[0]),int(x[2]),int(x[1])) for x in f]);mesh.update()
 ob=bpy.data.objects.new(name,mesh);bpy.context.collection.objects.link(ob)
 color=mesh.color_attributes.new(name='OriginalVertexCoat',type='FLOAT_COLOR',domain='POINT')
 for i,col in enumerate(c):color.data[i].color=(*col,1.)
 group=ob.vertex_groups.new(name='head');group.add(list(range(len(v))),1.,'REPLACE')
 for poly in mesh.polygons:poly.use_smooth=True
 return ob
old=obj('Original explorer head (reference)',P,C,I);old.location.x=-.42
new=obj('Explorador original - crown and jaw study',verts,colors,faces)
bpy.ops.wm.save_as_mainfile(filepath=str(out/'Explorer-head-close-study.blend'))
print(json.dumps(stats))
