#!/usr/bin/env python3
"""Local V49 atlas derivation, no automatic downloads or external code."""
import argparse, hashlib, io, json, zipfile
from pathlib import Path
import numpy as np
from PIL import Image

ARCHIVE_HASH = "d8a1e92ca29fcf444f36eea59b9348a5bbdb4559b26409f6b81da6c4b27b14d1"
MAPS = {
    "Color": "bdaaee01e7fc92c7601c806fc697155d64e820cab561994f01032e3b2ab1ac0d",
    "NormalGL": "08ccb34e02463f22f6c9198ae9a4ec665e60f846e19043200d530c7c34f55c19",
    "Roughness": "80c674a95449452f132d78b6bb644de26f9925fd0bbb23411eca84b56b80507a",
}
def sha(data):
    return hashlib.sha256(data).hexdigest()

def main():
    p = argparse.ArgumentParser()
    p.add_argument("archive", type=Path)
    p.add_argument("out", type=Path)
    a = p.parse_args()
    assert sha(a.archive.read_bytes()) == ARCHIVE_HASH
    a.out.mkdir(parents=True, exist_ok=True)
    maps = {}
    meta = {}
    with zipfile.ZipFile(a.archive) as z:
        for key, digest in MAPS.items():
            name = f"PaintedMetal005_1K-JPG_{key}.jpg"
            raw = z.read(name)  # only image maps; never execute/load included scene files
            assert sha(raw) == digest
            img = Image.open(io.BytesIO(raw))
            assert img.size == (1024, 1024)
            img.verify()
            img = Image.open(io.BytesIO(raw)).convert("RGB")
            maps[key] = np.array(img.resize((384, 384), Image.Resampling.LANCZOS), dtype=np.float32) / 255.0
            meta[key] = {"file":name, "size_bytes":len(raw), "sha256":digest, "resolution":[1024,1024]}
    # Actual source albedo is red. Use its luminance texture and normalize
    # around a light neutral base; vertex colors retain Aurora's green paint.
    rgb = maps["Color"]
    lum = rgb @ np.array([.2126,.7152,.0722], dtype=np.float32)
    p10, med, p90 = np.percentile(lum, [10,50,90])
    neutral = np.clip(.90 + .12 * (lum-med)/max(.04, p90-p10), .62, 1.0)
    # Same-angle visual review: the first material looked too much like
    # stone on the small rover. Retain 45% modulation relative to white.
    neutral = 1.0 + (neutral-1.0)*.45
    color = np.repeat(neutral[:,:,None],3,axis=2)
    # NormalGL Y+; modest normal strength. Normalize resampled vectors,
    # preserve the sign of both tangent axes; no DirectX conversion.
    normal = maps["NormalGL"]*2-1
    normal[:,:,:2] *= .85
    normal /= np.maximum(np.linalg.norm(normal, axis=2, keepdims=True), 1e-6)
    normal = normal*.5+.5
    # The original .49 roughness slider multiplies this map; keep a painted
    # dielectric sheen, avoid making the vehicle look like very shiny chrome.
    rough = np.clip(.74 + maps["Roughness"][:,:,0]*.66, .74, 1.0)
    # Preserve the original base coat with subtler roughness contrast.
    rough = 1.0 + (rough-1.0)*.70
    rough = np.repeat(rough[:,:,None],3,axis=2)
    specs = {
        "rover_paint_color.png": (color,[1.,1.,1.]),
        "rover_paint_normal.png": (normal,[.5,.5,1.]),
        "rover_paint_rough.png": (rough,[1.,1.,1.]),
    }
    output = {}
    for name,(patch,flat) in specs.items():
        atlas = np.empty((512,512,3),np.float32)
        atlas[:]=flat
        atlas[:384,:384]=patch
        # UVs stay inside the 384 patch, with at least 12 px of guard
        # padding. Flat UVs sample the neutral bottom-right patch; mipmaps
        # have a broad gap before reaching photographic pixels.
        im=Image.fromarray(np.rint(atlas*255).astype(np.uint8), "RGB")
        f=a.out/name
        im.save(f, optimize=True)
        output[name]={"sha256":sha(f.read_bytes()), "bytes":f.stat().st_size, "resolution":[512,512]}
    print(json.dumps({"archive":{"sha256":ARCHIVE_HASH,"bytes":a.archive.stat().st_size},"source_maps":meta,"outputs":output,"source_luminance_p10_med_p90":[float(p10),float(med),float(p90)]},indent=2))
if __name__=="__main__":
    main()
