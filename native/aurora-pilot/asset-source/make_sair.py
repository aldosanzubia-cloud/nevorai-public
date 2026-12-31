import sys,json,struct,hashlib,numpy as np
from pathlib import Path
src=Path(sys.argv[1]).read_bytes(); assert hashlib.sha256(src).hexdigest()=='f1cf68abb0bf2d32638ffdd4f3365333d3078faf0fb592589d10da15055521bb'
n=struct.unpack_from('<I',src,12)[0];doc=json.loads(src[20:20+n]);assert src[24+n:28+n]==b'BIN\x00';data=bytearray(src[28+n:]);
def arr(i):
 a=doc['accessors'][i];v=doc['bufferViews'][a['bufferView']];k={'VEC3':3,'VEC4':4}[a['type']];assert a['componentType']==5126 and v.get('byteStride',k*4)==k*4
 return np.ndarray((a['count'],k),dtype='<f4',buffer=data,offset=v.get('byteOffset',0)+a.get('byteOffset',0))
def attrs(i):return doc['meshes'][i]['primitives'][0]['attributes']
def reshape(i,center,scale):
 a=attrs(i);p=arr(a['POSITION']);normal=arr(a['NORMAL']);p[:]=(p-np.array(center))*np.array(scale)+center;normal[:]=normal/np.array(scale);normal[:]/=np.maximum(np.linalg.norm(normal,axis=1,keepdims=True),1e-12);d=doc['accessors'][a['POSITION']];d['min']=p.min(0).tolist();d['max']=p.max(0).tolist()
a=attrs(0);p=arr(a['POSITION']);col=arr(a['COLOR_0']);old=col.copy();r,g,b=old.T;y=p[:,1];x=np.abs(p[:,0]);base=np.clip(old.max(1)/.52,.48,1.15)
coat=(y>.89)&(r>.27)&(r>g*1.18)&(g>b*1.18);col[coat]=base[coat,None]*[.135,.335,.185]
pants=(y<.9)&(g>r*1.12)&(g>b*1.07);col[pants]=np.clip(old[pants].max(1)/.287,.78,1.25)[:,None]*[.105,.145,.177]
stripe=coat&(x>.22)&(y>1.18)&(y<1.31);col[stripe]=base[stripe,None]*[.73,.44,.10]
badge=coat&(p[:,0]>.035)&(p[:,0]<.115)&(y>1.16)&(y<1.245)&(p[:,2]<-.075);col[badge]=[.52,.63,.29]
a=attrs(1);p=arr(a['POSITION']);col=arr(a['COLOR_0']);old=col.copy();r,g,b=old.T
hair=(p[:,1]>1.59)&(r<.42)&(g<.35)&(b<.30)&(r>g*1.07)
col[hair]=np.clip(old[hair].mean(1)/.19,.6,1.5)[:,None]*[.12,.13,.12]
skin=(r>.60)&(r>g*1.10)&(g>b*1.07);col[skin]=np.clip(old[skin]*[.89,.86,.82],0,1)
reshape(1,[0,1.585,0],[1.055,.988,1.022])
a=attrs(2);col=arr(a['COLOR_0']);old=col.copy();col[:]=np.clip(old.max(1)/.546,.45,1.18)[:,None]*[.35,.29,.12]
reshape(2,[0,1.337,.084],[.84,.79,.82])
assert coat.sum()>200 and pants.sum()>100 and stripe.sum()>10 and hair.sum()>30
j=json.dumps(doc,separators=(',',':')).encode();j+=b' '*((-len(j))%4);data+=b'\0'*((-len(data))%4)
out=struct.pack('<4sII',b'glTF',2,12+8+len(j)+8+len(data))+struct.pack('<I4s',len(j),b'JSON')+j+struct.pack('<I4s',len(data),b'BIN\0')+data
Path(sys.argv[2]).write_bytes(out);print('Sair original-derived',len(out),hashlib.sha256(out).hexdigest(),'coat/pants/stripe/badge/hair/skin',*[int(t.sum()) for t in [coat,pants,stripe,badge,hair,skin]])
