"""Generate seamless, original grass/earth aggregate detail for Aurora.
Three periodic spectral fields: grass blade clusters, granular soil, patch mask.
Baked blend uses one albedo sample at runtime; no external image, model or shader.
"""
from pathlib import Path
import numpy as np
from PIL import Image

N=512
rng=np.random.default_rng(73102)
ky=np.fft.fftfreq(N)[:,None]*N
kx=np.fft.fftfreq(N)[None,:]*N

def spectral(cx,cy):
    noise=rng.normal(0,1,(N,N))
    smooth=np.exp(-0.5*((kx/cx)**2+(ky/cy)**2))
    field=np.fft.ifft2(np.fft.fft2(noise)*smooth).real
    return field/max(float(field.std()),1e-9)

grass=spectral(87,34)*.64+spectral(24,41)*.36
soil=spectral(115,115)*.60+spectral(35,28)*.40
mask=np.clip(.48+spectral(5,5)*.27,0,1)
# Neutral high-value material detail modulates already-authored earth colors.
# Use independent frequencies and a blend mask; each field is periodic.
g=np.clip(.93+.045*grass,.76,1.0)
d=np.clip(.88+.052*soil,.71,1.0)
blend=g*(1-mask)+d*mask
rgb=np.stack([blend*(.99+.015*mask),blend,blend*(1.0-.035*mask)],axis=-1)
out=Path(__file__).resolve().parent.parent/'assets/terrain/aurora-earth-detail.png'
out.parent.mkdir(exist_ok=True)
Image.fromarray(np.round(np.clip(rgb,0,1)*255).astype(np.uint8),'RGB').save(out,optimize=False)
print(out)
