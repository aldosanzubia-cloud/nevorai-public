"""Two original, non-musical, cyclic mechanical foley layers. No external data."""
import hashlib
import json
import math
import wave
from pathlib import Path
import numpy as np

OUT = Path(__file__).resolve().parents[1] / "assets/audio"
RATE, DURATION = 24000, 2
N = RATE * DURATION
F = np.fft.rfftfreq(N, 1 / RATE)
RNG = np.random.default_rng(49019)

def noise_band(low, high):
    """Circularly filtered noise: no discontinuous splice, no musical notes."""
    spec = np.fft.rfft(RNG.standard_normal(N))
    mask = (1 - np.exp(-((F / low) ** 4))) * np.exp(-((F / high) ** 4))
    y = np.fft.irfft(spec * mask, N)
    return y / (y.std() + 1e-10)

def finish(name, y, peak):
    y -= y.mean()
    # Rotate the circular waveform to a low-amplitude, low-slope boundary.
    # No fade to silence (which would pulse at each loop).
    jumps = np.abs(y - np.roll(y, 1))
    slopes = np.abs(y - 2 * np.roll(y, 1) + np.roll(y, 2))
    cut = int(np.argmin(np.abs(y) + 2*jumps + slopes))
    y = np.roll(y, -cut)
    y *= peak / np.max(np.abs(y))
    pcm = np.rint(y * 32767).astype("<i2")
    dest = OUT / (name + ".wav")
    with wave.open(str(dest), "wb") as f:
        f.setparams((1, 2, RATE, N, "NONE", "not compressed"))
        f.writeframes(pcm.tobytes())
    normalized = pcm.astype(np.float64)/32768
    return dict(name=dest.name, duration_seconds=DURATION, sample_rate=RATE,
                channels=1, peak_dbfs=20*math.log10(float(np.max(np.abs(normalized)))),
                rms_dbfs=20*math.log10(float(np.sqrt(np.mean(normalized**2)))),
                loop_seam_difference=float(abs(normalized[0]-normalized[-1])),
                loop_seam_curvature=float(abs(normalized[1]-2*normalized[0]+normalized[-1])),
                sha256=hashlib.sha256(dest.read_bytes()).hexdigest())

# Filtered electromagnetic whirr plus diffuse chassis vibration; no note
# sequence, no engine samples, no score. Narrow mechanical noise bands evoke
# stator and rotor without synthesizing tonal musical material.
motor = .48*noise_band(58, 175) + .32*noise_band(230, 510) + .14*noise_band(800, 2200)
rolling = .58*noise_band(44, 210) + .48*noise_band(220, 1200) + .21*noise_band(1100, 3700)
report = [finish("rover_motor_v49", motor, .32), finish("rover_rolling_v49", rolling, .28)]
(OUT / "rover_foley_manifest.json").write_text(json.dumps({
    "origin": "Original procedural nonmusical mechanical foley. Seed 49019; no external assets/samples/music/training data.",
    "generator": "asset-source/create_rover_foley.py",
    "files": report
}, indent=2) + "\n")
for item in report:
    print(item)
