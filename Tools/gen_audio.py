#!/usr/bin/env python3
"""Generate loopable engine sounds, SFX and a music loop as 16-bit mono WAV (22.05 kHz)."""
import os, sys, wave
import numpy as np

SR = 22050
OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(__file__), "..", "Content-Source", "Audio")
os.makedirs(OUT, exist_ok=True)

def write(name, x, gain=0.8):
    x = np.asarray(x, float)
    x = x / (np.max(np.abs(x)) + 1e-9) * gain
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((x * 32767).astype(np.int16).tobytes())

def loop_engine(f0, harm, noise=0.05, wobble=0.0, secs=1.0, rough=0.0):
    """Exact-period loop: f0 snapped so integer cycles fit in the clip."""
    n = int(SR * secs)
    cycles = max(1, round(f0 * secs)); f = cycles / secs
    t = np.arange(n) / SR
    x = np.zeros(n)
    for k, a in enumerate(harm, start=1):
        x += a * np.sin(2 * np.pi * f * k * t + k * 0.7)
    if wobble:
        x *= 1 + wobble * np.sin(2 * np.pi * (cycles // 2 or 1) / secs * t)
    if rough:
        x += rough * np.sign(np.sin(2 * np.pi * f * 0.5 * t)) * np.sin(2 * np.pi * f * t)
    r = np.random.default_rng(3).normal(0, 1, n)
    # circular low-pass for loop-safe noise
    k = np.ones(24) / 24; r = np.real(np.fft.ifft(np.fft.fft(r) * np.fft.fft(k, n)))
    return x + noise * r * 4

# Engine families (pitch is scaled at runtime by RPM)
write("S_Eng_I4",      loop_engine(110, [1, .55, .35, .2, .12], .06, .08))
write("S_Eng_V6",      loop_engine(85,  [1, .7, .5, .3, .2, .1], .07, .12))
write("S_Eng_V8",      loop_engine(60,  [1, .8, .6, .45, .3, .2, .12], .09, .2, rough=.15))
write("S_Eng_Rotary",  loop_engine(160, [.7, .4, .9, .3, .5, .2], .05, .03))
write("S_Eng_Diesel",  loop_engine(48,  [1, .35, .6, .15, .3], .12, .3, rough=.25))
write("S_Eng_Electric",loop_engine(300, [1, .25, .5, .12], .01, .0))

r = np.random.default_rng(5)
def env(n, a, d): 
    t = np.arange(n) / SR; return np.minimum(t / a, 1) * np.exp(-t / d)

n = int(SR * .12); t = np.arange(n) / SR
write("S_UI_Click", np.sin(2*np.pi*880*t) * env(n, .002, .03))
n = int(SR * .35); t = np.arange(n) / SR
write("S_Coin", (np.sin(2*np.pi*1318*t) + .6*np.sin(2*np.pi*1760*(t>.08)*t)) * env(n, .002, .12))
n = int(SR * .6); t = np.arange(n) / SR
write("S_Buy", (np.sin(2*np.pi*523*t) + np.sin(2*np.pi*659*np.maximum(t-.1,0)) + np.sin(2*np.pi*784*np.maximum(t-.2,0))) * env(n, .003, .25))
n = int(SR * 1.0); t = np.arange(n) / SR
nz = r.normal(0, 1, n); k = np.ones(40)/40; nz = np.convolve(nz, k, 'same')
write("S_Nitro", nz * np.minimum(t/.08,1) * np.exp(-t/.6) + .3*np.sin(2*np.pi*(300+400*t)*t))
n = int(SR * .5); t = np.arange(n) / SR
write("S_Crash", r.normal(0,1,n) * np.exp(-t/.08) + np.sin(2*np.pi*70*t)*np.exp(-t/.15))
n = int(SR * .5); t = np.arange(n) / SR
write("S_Beep", np.sin(2*np.pi*660*t) * np.minimum(1, (.5-t)/.05) * np.minimum(t/.005,1))
n = int(SR * 1.2); t = np.arange(n) / SR
write("S_Go", np.sin(2*np.pi*990*t) * np.minimum(t/.005,1) * np.exp(-t/.5))
n = int(SR * 2.0); t = np.arange(n)/SR
sk = r.normal(0,1,n); sk = np.convolve(sk, np.ones(6)/6, 'same') - np.convolve(sk, np.ones(60)/60, 'same')
write("S_Skid", sk * (0.5 + .5*np.sin(2*np.pi*3*t)), .5)

# Music: 8-bar loop, 120 bpm, simple synth arp + bass + kick (loop-safe)
bpm = 120; beat = 60 / bpm; bars = 8; total = int(SR * beat * 4 * bars)
mus = np.zeros(total)
def note(freq, start, dur, wave="saw", amp=.3):
    s = int(start * SR); n = int(dur * SR); t = np.arange(n) / SR
    if wave == "saw": w = 2 * ((t * freq) % 1) - 1
    elif wave == "sq": w = np.sign(np.sin(2*np.pi*freq*t))
    else: w = np.sin(2*np.pi*freq*t)
    e = np.minimum(t/.005, 1) * np.exp(-t/(dur*.7))
    seg = w * e * amp; end = min(total, s + n); mus[s:end] += seg[:end - s]
prog = [57, 53, 48, 55] * 2   # Am F C G
for b, root in enumerate(prog):
    for i in range(16):       # 16th arp
        st = (b * 16 + i) * beat / 4
        chord = [root, root + 3 + (root in (53, 48, 55)) , root + 7, root + 12]
        note(440 * 2 ** ((chord[i % 4] + 12 - 69) / 12), st, beat / 4 * .9, "sq", .12)
    for i in range(4):
        note(440 * 2 ** ((root - 24 - 69) / 12), (b * 4 + i) * beat, beat * .9, "saw", .35)
    for i in range(4):        # kick
        st = (b * 4 + i) * beat; n = int(.18 * SR); t = np.arange(n) / SR
        kick = np.sin(2*np.pi*(120*np.exp(-t*25)+40)*t) * np.exp(-t/.07) * .6
        s = int(st * SR); mus[s:s+n] += kick[:max(0, min(n, total - s))]
write("S_Music_Loop", mus, .6)
print("audio ->", os.path.abspath(OUT))
