"""Weathered derivative of the existing local source asphalt_02 (keep original).
Lower broad crack shadows, preserve fine granular detail; no outside source.
"""
from pathlib import Path
from PIL import Image, ImageFilter
import numpy as np
root=Path(__file__).resolve().parents[1]
src=root/"assets/scans/asphalt_02-color.jpg"
dst=root/"assets/scans/asphalt_02-soft-color.jpg"
im=Image.open(src).convert("RGB")
a=np.asarray(im,dtype=np.float32)
l=im.convert("L")
# Wrapped pad protects tile edges. A broad, precisely local luminance baseline
# lifts cracks only, with fine grain retained in the original channels.
pad=40
arr=np.pad(np.asarray(l),pad,mode="wrap")
smooth=np.asarray(Image.fromarray(arr).filter(ImageFilter.GaussianBlur(1.6)),dtype=np.float32)[pad:-pad,pad:-pad]
broad=np.asarray(Image.fromarray(arr).filter(ImageFilter.GaussianBlur(10)),dtype=np.float32)[pad:-pad,pad:-pad]
delta=np.maximum(broad-smooth-5,0)
lift=np.minimum(delta*.72,32)
out=np.uint8(np.clip(a+lift[:,:,None],0,255)+.5)
Image.fromarray(out,"RGB").save(dst,quality=96,subsampling=0)
print(f"lift: mean {lift.mean():.3f}, max {lift.max():.3f}, area >2px lightness {(lift>2).mean():.4%}")
