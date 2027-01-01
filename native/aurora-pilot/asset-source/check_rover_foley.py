"""Validate the original PCM sources, provenance, level and loop continuity."""
import hashlib
import json
import math
import wave
from pathlib import Path
import numpy as np

out = Path(__file__).resolve().parents[1] / "assets/audio"
doc = json.loads((out / "rover_foley_manifest.json").read_text())
assert len(doc["files"]) == 2
for item in doc["files"]:
    p = out / item["name"]
    assert hashlib.sha256(p.read_bytes()).hexdigest() == item["sha256"]
    with wave.open(str(p), "rb") as f:
        assert (f.getnchannels(), f.getsampwidth(), f.getframerate(), f.getnframes()) == (1,2,24000,48000)
        y=np.frombuffer(f.readframes(48000),dtype="<i2").astype(float)/32768
    peak=float(np.max(np.abs(y)))
    rms=float(np.sqrt(np.mean(y**2)))
    seam=float(abs(y[0]-y[-1]))
    curvature=float(abs(y[1]-2*y[0]+y[-1]))
    assert .2<peak<.34 and .025<rms<.12 and abs(y.mean())<.0001
    assert seam < .004 and curvature < .012
    assert math.isclose(20*math.log10(peak),item["peak_dbfs"],abs_tol=1e-9)
    assert math.isclose(20*math.log10(rms),item["rms_dbfs"],abs_tol=1e-9)
    assert seam==item["loop_seam_difference"] and curvature==item["loop_seam_curvature"]
    assert p.stat().st_size==96044
print("PASS 2 original mono 24 kHz/16-bit PCM foley loops, 192,088 bytes; exact hashes, bounded levels, clean loop seams.")
