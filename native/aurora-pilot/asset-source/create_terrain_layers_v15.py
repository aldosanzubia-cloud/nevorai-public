"""Original periodic grass, granular earth and stone blend, baked one albedo.
ORM red=neutral AO, green=macro roughness, blue=nonmetal. No external textures."""
from pathlib import Path
import numpy as np
from PIL import Image
root=Path(__file__).parent.parent/"assets/terrain"
rng=np.random.default_rng(7739241)
n=1024
def field(size,grid):
    # wrap interpolation exactly across tile lines, genuine generated samples.
    x=np.arange(size,dtype=np.float32)*grid/size
    f=np.floor(x).astype(int)%grid;t=x-np.floor(x); t=t*t*(3-2*t)
    ix=(f+1)%grid
    g=rng.random((grid,grid),dtype=np.float32)
    a=g[f[:,None],f[None,:]]*(1-t[None,:])+g[f[:,None],ix[None,:]]*t[None,:]
    b=g[ix[:,None],f[None,:]]*(1-t[None,:])+g[ix[:,None],ix[None,:]]*t[None,:]
    return a*(1-t[:,None])+b*t[:,None]
coarse=field(n,8); mid=field(n,31); fine=field(n,137)
grain=rng.random((n,n),dtype=np.float32)
stone_mask=np.clip((field(n,45)*.64+field(n,127)*.36-.65)*4,0,.82)
soil_mask=np.clip((coarse*.57+mid*.43-.34)*1.9,0,.90)*(1-stone_mask)
grass_mask=1-soil_mask-stone_mask
# Neutral-ish texture multiplies the world's existing vertex-color hue.
detail=.88+.12*(fine-.5)+.10*(grain-.5)+.09*(mid-.5)
grass=np.clip(detail[...,None]*np.array([.89,.98,.84]),0,1)
soil=np.clip((.93+.18*(grain-.5)+.09*(fine-.5))[...,None]*np.array([.99,.88,.75]),0,1)
stone=np.clip((.96+.14*(fine-.5)+.10*(grain-.5))[...,None]*np.array([.99,.98,.95]),0,1)
albedo=grass*grass_mask[...,None]+soil*soil_mask[...,None]+stone*stone_mask[...,None]
Image.fromarray(np.uint8(np.clip(albedo*255,0,255)),"RGB").save(root/"aurora-earth-layers-v15.png",optimize=True)
r=field(128,7)*.7+field(128,17)*.3
orm=np.zeros((128,128,3),np.uint8);orm[:,:,0]=255;orm[:,:,1]=np.uint8(238+17*r);orm[:,:,2]=0
Image.fromarray(orm,"RGB").save(root/"aurora-earth-orm-v15.png",optimize=True)
print("grass/soil/stone mean blend",float(grass_mask.mean()),float(soil_mask.mean()),float(stone_mask.mean()))
