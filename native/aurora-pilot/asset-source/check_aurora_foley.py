"""Verify actual authored WAV assets against deterministic manifest."""
from pathlib import Path
import hashlib, json, wave, math
import numpy as np
root=Path(__file__).resolve().parents[1]/"assets/audio"
doc=json.loads((root/"audio_manifest.json").read_text())
assert len(doc["files"])==13
total=0
for a in doc["files"]:
    path=root/a["name"]
    assert hashlib.sha256(path.read_bytes()).hexdigest()==a["sha256"]
    total+=path.stat().st_size
    with wave.open(str(path),'rb') as w:
        assert w.getnchannels()==1 and w.getsampwidth()==2 and w.getframerate()==24000
        n=w.getnframes()
        assert abs(n/w.getframerate()-a["duration_seconds"])<1e-9
        samples=np.frombuffer(w.readframes(n),dtype='<i2').astype(np.float64)/32768
    peak=np.max(np.abs(samples))
    rms=np.sqrt(np.mean(samples**2))
    assert 0<rms<=.12 and 0<peak<=.41
    assert math.isclose(20*math.log10(peak),a["peak_dbfs"],abs_tol=1e-6)
    assert math.isclose(20*math.log10(rms),a["rms_dbfs"],abs_tol=1e-6)
    if path.name.startswith("rain_"):
        assert n==24000*8 and abs(samples[0]-samples[-1])<.02
    elif path.name.startswith("step_"):
        assert n/24000/.95<.235
print(f"PASS 13 original mono 24kHz/16-bit PCM files, {total:,} bytes, bounded peaks/rms, loop joins <.02, footstep duration below cooldown.")
