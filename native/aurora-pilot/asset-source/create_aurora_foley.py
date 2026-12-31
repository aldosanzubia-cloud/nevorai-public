"""Original NÉVORAI foley. No samples, music, melodic material or external data."""
import math, wave, hashlib, json
from pathlib import Path
import numpy as np
OUT=Path(__file__).resolve().parents[1]/"assets/audio"
RATE=24000
OUT.mkdir(parents=True, exist_ok=True)

def band_noise(n, rng, low, high, power=1.0):
    x=rng.standard_normal(n)
    f=np.fft.rfftfreq(n,1/RATE)
    spec=np.fft.rfft(x)
    band=(1-np.exp(-(f/max(low,1))**4))*np.exp(-(f/max(high,1))**4)
    y=np.fft.irfft(spec*band,n)
    return y/(np.std(y)+1e-10)

def finish(x, peak, name, loop=False):
    x=x-np.mean(x)
    x=x/(np.max(np.abs(x))+1e-12)*peak
    data=np.rint(np.clip(x,-.999,.999)*32767).astype('<i2')
    dest=OUT/(name+".wav")
    with wave.open(str(dest),"wb") as w:
        w.setparams((1,2,RATE,len(data),"NONE","not compressed"))
        w.writeframes(data.tobytes())
    return dict(name=dest.name, duration_seconds=len(data)/RATE, sample_rate=RATE, channels=1,
                peak_dbfs=20*math.log10(np.max(np.abs(data.astype(float)))/32768),
                rms_dbfs=20*math.log10(np.sqrt(np.mean((data.astype(float)/32768)**2))),
                loop_seam_difference=float(abs(int(data[0])-int(data[-1]))/32768) if loop else None,
                sha256=hashlib.sha256(dest.read_bytes()).hexdigest())

def rain():
    n=RATE*8
    rng=np.random.default_rng(144551)
    y=.20*band_noise(n,rng,380,7000)+.11*band_noise(n,rng,80,1100)
    # Circular impulses with stochastic short splash tails, no splice at loop boundary.
    for _ in range(850):
        off=int(rng.integers(n))
        l=int(rng.integers(65,280))
        t=np.arange(l)/RATE
        tap=band_noise(l,rng,850,6300)*np.exp(-t/rng.uniform(.0008,.0038))
        tap*=np.minimum(1,t/.0004)
        y[(off+np.arange(l))%n]+=tap*rng.uniform(.08,.31)
    # Periodic full-frequency field and muffled under-roof field from same seed.
    f=np.fft.rfftfreq(n,1/RATE)
    indoor=np.fft.irfft(np.fft.rfft(y)*np.exp(-(f/1200)**2),n)
    return [finish(y,.30,"rain_open",True), finish(indoor,.27,"rain_shelter",True)]

def step(index, surface):
    rng=np.random.default_rng(990+index+{"dry":0,"wet":30,"interior":60}[surface])
    n=int(RATE*.205)
    t=np.arange(n)/RATE
    # Shoe sole contact + scuff (aperiodic noise with two transient envelopes).
    heel=np.exp(-t/.016)*np.minimum(1,t/.0017)
    toe_t=np.maximum(t-.060,0)
    toe=(t>.060)*np.exp(-toe_t/.025)*np.minimum(1,toe_t/.0015)
    low=band_noise(n,rng,55,380)
    textured=band_noise(n,rng,400,3200)
    y=.44*low*heel+.17*low*toe
    if surface=="dry":
        y+=.30*textured*heel+.18*band_noise(n,rng,1300,5600)*toe
    elif surface=="wet":
        y+=.32*band_noise(n,rng,900,6500)*heel+.32*band_noise(n,rng,500,5000)*toe
        y+=.12*textured*np.exp(-t/.070)*np.minimum(1,t/.008)
    else:
        y+=.13*band_noise(n,rng,190,1500)*heel+.08*textured*toe
    # Fade endpoints to zero, including final truncation.
    y*=np.minimum(1,(n-np.arange(n)-1)/160)
    y[0]=0
    return finish(y,.36,"step_%s_%d"%(surface,index))

def scanner():
    rng=np.random.default_rng(70331)
    n=int(RATE*.28)
    t=np.arange(n)/RATE
    y=np.zeros(n)
    # Relay snap and short air vent; no pitches or sequence of musical notes.
    for off,dur,a in [(.013,.023,.8),(.100,.065,.48)]:
        x=np.maximum(t-off,0)
        env=(t>off)*np.minimum(1,x/.001)*np.exp(-x/dur)
        y+=a*band_noise(n,rng,420,4700)*env
    y*=np.minimum(1,(n-np.arange(n)-1)/180)
    y[0]=0
    return finish(y,.40,"scanner_confirm")

def scan():
    rng=np.random.default_rng(130509)
    n=int(RATE*.34)
    t=np.arange(n)/RATE
    # A mechanical click followed by a short expanding filtered-noise pulse.
    click=band_noise(n,rng,550,5900)*np.exp(-t/.013)*np.minimum(1,t/.001)
    sweep=(.20*band_noise(n,rng,160,900)+.25*band_noise(n,rng,1200,5200))
    pulse=np.sin(np.pi*np.minimum(1,t/.30))**2
    y=.6*click+sweep*pulse
    y*=np.minimum(1,(n-np.arange(n)-1)/180)
    y[0]=0
    return finish(y,.40,"scanner_sweep")

report=rain()
for surf in ["dry","wet","interior"]:
    for i in range(3):report.append(step(i,surf))
report.append(scanner())
report.append(scan())
(OUT/"audio_manifest.json").write_text(json.dumps(dict(origin="Deterministic original procedural nonmusical foley: generated noise and transients; no external samples.", files=report),indent=2)+"\n")
for item in report: print(item)
