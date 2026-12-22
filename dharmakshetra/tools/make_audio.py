#!/usr/bin/env python3
"""Synthesises every sound of the game (no samples). Needs numpy; music is encoded with ffmpeg (libvorbis).
Usage: tools/make_audio.py [OUT_DIR] [name ...]"""
import os, subprocess, sys, wave
import numpy as np

SR = 32000
OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(os.path.abspath(__file__)), "../assets/audio")
ONLY = set(sys.argv[2:])
rng = np.random.default_rng(108)
SA = 138.59  # C#3

def T(d): return np.arange(int(d * SR)) / SR
def noise(n): return rng.uniform(-1, 1, n)
def db(x): return 10 ** (x / 20)
def st(semi, base=SA): return base * 2 ** (semi / 12)

def band(x, lo, hi):
    """Smooth-edged FFT band filter."""
    n = len(x); f = np.fft.rfftfreq(2 * n, 1 / SR); X = np.fft.rfft(x, 2 * n)
    g = 1 / (1 + (np.maximum(lo, 1e-3) / np.maximum(f, 1e-3)) ** 4) / (1 + (f / hi) ** 4)
    return np.fft.irfft(X * g)[:n]

def fade(x, a=0.002, r=0.01):
    x = x.copy(); na, nr = max(1, int(a * SR)), max(1, int(r * SR))
    x[:na] *= np.linspace(0, 1, na); x[-nr:] *= np.linspace(1, 0, nr) ** 2
    return x

# ---------- instruments ----------
def pluck(freq, dur, bright=0.6, buzz=0.5, bend=None, decay=0.996):
    """Karplus-Strong string with a jawari-like buzz. bend: [(time, semitones)] glide (meend)."""
    P = 128; base = SR / (P + 0.5)
    r = np.full(int(dur * SR), freq / base)
    if bend:
        t = T(dur); r *= 2 ** (np.interp(t, [b[0] for b in bend], [b[1] for b in bend]) / 12)
    pos = np.cumsum(r) - r[0]
    n = int(pos[-1]) + 3; blocks = n // P + 2
    e = noise(P); e = e * bright + np.roll(np.convolve(np.r_[e, e, e], np.ones(9) / 9, "same")[P:2 * P], 0) * (1 - bright) * 2
    e -= np.roll(e, P // 6) * 0.7
    e -= e.mean()
    y = np.zeros((blocks, P)); prev_last = 0.0; cur = e
    d = decay ** (freq / 200)  # higher strings ring shorter
    d = decay
    for b in range(blocks):
        y[b] = cur
        sh = np.r_[prev_last, cur[:-1]]; prev_last = cur[-1]
        cur = d * (0.5 * cur + 0.5 * sh)
    y = y.ravel()
    x = np.interp(pos, np.arange(len(y)), y)
    x /= np.abs(x).max() + 1e-9
    if buzz:
        env = np.exp(-T(dur) * 2.5)[:len(x)]
        z = np.tanh(3.5 * x + 0.9 * env) - np.tanh(0.9 * env)
        z = band(z, 700, 7000)
        x = x * (1 - buzz * 0.5) + z * buzz * 0.8
    return fade(x, 0.001, min(0.08, dur * 0.3))

def tanpura(freq, dur):
    """Additive drone string: overtones bloom one after another, as on a curved bridge."""
    t = T(dur); x = np.zeros(len(t))
    for k in range(1, 26):
        if freq * k > SR * 0.42: break
        peak = 0.06 + 0.035 * (26 - k)
        env = np.exp(-0.5 * ((t - peak) / (0.25 + 0.6 / k ** 0.4)) ** 2) * 0.8 + np.exp(-t * (0.5 + 0.12 * k)) * 0.5
        x += np.sin(2 * np.pi * freq * k * (1 + 0.00004 * k * k) * t + k * 1.7) * env / k ** 0.75
    x *= 1 - np.exp(-t * 90)
    return fade(x / np.abs(x).max(), 0.004, 0.5)

def flute(freq, dur, bend=None, breath=0.05):
    t = T(dur); s = np.interp(t, [b[0] for b in bend], [b[1] for b in bend]) if bend else np.zeros(len(t))
    vib = 0.18 * np.sin(2 * np.pi * 5.1 * t) * np.clip((t - 0.35) * 2, 0, 1)
    ph = 2 * np.pi * np.cumsum(freq * 2 ** ((s + vib) / 12)) / SR
    x = np.sin(ph) + 0.28 * np.sin(2 * ph + 0.4) + 0.10 * np.sin(3 * ph) + 0.03 * np.sin(4 * ph)
    x += band(noise(len(t)), 1200, 5000) * breath * 4
    env = np.minimum(1, t / 0.09) * np.minimum(1, (dur - t) / min(0.22, dur * 0.4))
    return x * np.clip(env, 0, 1) ** 1.3 * (0.92 + 0.08 * np.sin(2 * np.pi * 5.1 * t)) * 0.7

def bell(freq, dur, parts=((1, 1, 1), (2.01, .6, 1.6), (2.98, .45, 2.2), (4.23, .3, 3), (5.43, .22, 4), (6.79, .12, 5)), k=2.0):
    t = T(dur); x = sum(a * np.sin(2 * np.pi * freq * r * t + r) * np.exp(-t * k * d) for r, a, d in parts if freq * r < SR * .45)
    return fade(x / 2.2, 0.001, 0.05)

def conch(freq, dur, rise=0.5):
    t = T(dur); f = freq * (1 - 0.10 * np.exp(-t / 0.12)) * (1 + 0.004 * np.sin(2 * np.pi * 4.6 * t))
    ph = 2 * np.pi * np.cumsum(f) / SR; op = np.clip(t / rise, 0, 1)
    x = sum(np.sin(k * ph + k) * a * op ** (0.35 * k) for k, a in enumerate((1, .75, .55, .34, .2, .12, .07), 1))
    x += band(noise(len(t)), 300, 2500) * 0.25
    env = np.clip(t / (rise * 0.7), 0, 1) * np.clip((dur - t) / min(0.6, dur * 0.4), 0, 1)
    return np.tanh(x * 0.6) * env ** 1.2 * 0.8

def na(f=415, dur=0.35, amp=1.0):  # ringing rim stroke
    t = T(dur)
    x = sum(a * np.sin(2 * np.pi * f * k * t + k) * np.exp(-t * d) for k, a, d in ((1, .35, 16), (2, 1, 13), (3, .8, 15), (4, .35, 24), (5, .2, 30)))
    return fade((x * .5 + band(noise(len(t)), 1500, 9000) * np.exp(-t * 260) * .9) * amp, .0006, .03)

def tin(f=415, dur=0.45, amp=1.0):  # open resonant stroke
    t = T(dur)
    x = sum(a * np.sin(2 * np.pi * f * k * t) * np.exp(-t * d) for k, a, d in ((1, 1, 8), (2, .35, 12), (3, .12, 20)))
    return fade((x * .6 + band(noise(len(t)), 900, 5000) * np.exp(-t * 300) * .5) * amp, .0006, .04)

def ge(f=82, dur=0.55, amp=1.0, glide=5):  # bass drum with the characteristic wrist slide
    t = T(dur); s = glide * np.clip((t - .03) / .16, 0, 1) * np.exp(-t * 1.5) + 7 * np.exp(-t * 60)
    ph = 2 * np.pi * np.cumsum(f * 2 ** (s / 12)) / SR
    x = (np.sin(ph) + .3 * np.sin(2 * ph) * np.exp(-t * 14)) * np.exp(-t * 6.5)
    return fade((x + band(noise(len(t)), 100, 900) * np.exp(-t * 120) * .5) * amp * .9, .001, .06)

def te(amp=1.0, dur=0.09, f=1100):  # dry closed stroke
    t = T(dur); return fade((band(noise(len(t)), f * .6, f * 3.5) * 1.4 + np.sin(2 * np.pi * 300 * t) * .4) * np.exp(-t * 65) * amp, .0006, .015)

def dhol(f=62, dur=0.6, amp=1.0, drive=2.2):
    t = T(dur); ph = 2 * np.pi * np.cumsum(f * (1 + 1.6 * np.exp(-t * 38))) / SR
    x = np.tanh(drive * np.sin(ph) * np.exp(-t * 7)) + band(noise(len(t)), 150, 1800) * np.exp(-t * 55) * .7
    return fade(x * amp * .8, .0008, .06)

def stick(amp=1.0, dur=0.12):
    t = T(dur); return fade((band(noise(len(t)), 1800, 8000) * np.exp(-t * 48) + .5 * np.sin(2 * np.pi * 520 * t) * np.exp(-t * 60)) * amp, .0005, .02)

def manjira(amp=1.0, dur=1.1, f=2350):
    return bell(f, dur, ((1, 1, 1), (1.012, .8, 1.1), (2.41, .5, 1.8), (3.9, .3, 2.6)), 4) * amp

def shaker(amp=1.0, dur=0.1):
    t = T(dur); return fade(band(noise(len(t)), 5000, 13000) * np.sin(np.pi * t / dur) ** 2 * amp, .003, .01)

def pad(freqs, dur):
    t = T(dur); x = np.zeros(len(t))
    for i, f in enumerate(freqs):
        for k in range(1, 6):
            for det in (-.0025, .002): x += np.sin(2 * np.pi * f * k * (1 + det) * t + i * 2 + k * det * 900) / k ** 1.6
    env = np.sin(np.pi * np.clip(t / dur, 0, 1)) ** .8
    return x * env / len(freqs) / 2

# ---------- mixing ----------
class Loop:
    """Circular stereo buffer: tails wrap to the start, so the seam is exact."""
    def __init__(s, dur): s.n = int(round(dur * SR)); s.dry = np.zeros((2, s.n)); s.wet = np.zeros((2, s.n))
    def add(s, x, at, g=1.0, pan=0.0, send=0.25):
        i = (int(round(at * SR)) + np.arange(len(x))) % s.n
        l, r = np.cos((pan + 1) * np.pi / 4) * g, np.sin((pan + 1) * np.pi / 4) * g
        for c, a in ((0, l), (1, r)):
            np.add.at(s.dry[c], i, x * a)
            if send: np.add.at(s.wet[c], i, x * a * send)
    def mix(s, room=1.8, lo=30):
        out = []
        for c in (0, 1):
            t = T(room); ir = band(noise(len(t)), 250, 5200) * np.exp(-t * 5.5 / room) * np.clip(t / .012, 0, 1); ir /= np.sqrt((ir ** 2).sum())
            h = np.zeros(s.n); h[:len(ir)] = ir
            H = np.fft.rfft(h); x = s.dry[c] + np.fft.irfft(np.fft.rfft(s.wet[c]) * H, s.n)
            f = np.fft.rfftfreq(s.n, 1 / SR); X = np.fft.rfft(x) * (f / np.sqrt(f * f + lo * lo)) ** 2
            out.append(np.fft.irfft(X, s.n))
        return np.array(out)

def reverb(x, room=1.0, wet=.3, tail=.6):
    x = np.r_[x, np.zeros(int(tail * SR))]; t = T(room); ir = band(noise(len(t)), 300, 6000) * np.exp(-t * 6 / room); ir /= np.sqrt((ir ** 2).sum())
    n = len(x) + len(ir); return fade(x + wet * np.fft.irfft(np.fft.rfft(x, n) * np.fft.rfft(ir, n), n)[:len(x)], .001, .12)

def master(x, rms_db, peak_db=-1.5):
    x = x - x.mean(axis=-1, keepdims=True); p = db(peak_db)
    x = x * db(rms_db) / np.sqrt((x ** 2).mean())
    a = np.abs(x); k = p * .7  # soft knee limiter, memoryless so loops stay seamless
    return np.where(a > k, np.sign(x) * (k + (p - k) * np.tanh((a - k) / (p - k))), x)

def seq(*parts):
    """parts: (time, signal, gain) -> mono"""
    n = max(int(t * SR) + len(s) for t, s, _ in parts); x = np.zeros(n)
    for t, s, g in parts: i = int(t * SR); x[i:i + len(s)] += s * g
    return x

# ---------- music ----------
S, r, R, g, G, m, M, P, d, D, n, N = range(12)

def drone(L, dur, every, notes, gain=.10):
    k = int(round(dur / every)); step = dur / k
    for i in range(k):
        semi = notes[i % len(notes)]
        L.add(tanpura(st(semi), min(4.6, dur / 2)), i * step, gain, -.35 + .7 * ((i % 4) / 3), .3)

def melody(L, notes, beat, start, fn, gain, pan, send, octave=0):
    """notes: (beats, semitone or None, optional grace offset the glide begins from)"""
    t = start
    for nt in notes:
        b, s = nt[0], nt[1]
        if s is not None:
            fr = nt[2] if len(nt) > 2 else 0
            L.add(fn(st(s + 12 * octave), b * beat, [(0, fr), (.05, fr), (.17, 0), (99, 0)] if fr else None), t * beat, gain, pan, send)
        t += b
    return t

def music_prep():
    b = 60 / 76; bars = 16; L = Loop(bars * 4 * b)  # 64 beats, about 50 s, raga Bhupali flavour
    drone(L, bars * 4 * b, b * 1.0, (P - 12, S, S, S - 12), .085)
    for i in range(0, bars, 4):
        ch = [(S, G, P), (S, P, D), (R, P, D), (S, G, P)][i // 4]
        L.add(pad([st(x) for x in ch], 5.6 * 4 * b), (i * 4 - 3) * b, .055, 0, .5)
    sit = lambda f, d_, bd: pluck(f, min(d_ * 1.9 + .5, 3.2), .45, .42, bd, .9975)
    fl = lambda f, d_, bd: flute(f, d_ * .97, bd)
    A = [(1, G + 12, -2), (.5, R + 12), (.5, S + 12), (1, D), (1, S + 12, -3), (1, R + 12), (1, G + 12, -2), (2, None)]
    B = [(.5, G + 12), (.5, P + 12), (1, D + 12, -2), (1, P + 12), (.5, G + 12), (.5, R + 12), (1, G + 12, -2), (1, R + 12), (2, S + 12)]
    C = [(.5, S), (.5, R), (.5, G), (.5, P), (1, D, -2), (1, S + 12), (.5, D), (.5, P), (1, G), (2, R)]
    E_ = [(.5, S + 12), (.5, D), (.5, P), (.5, G), (.5, P), (.5, G), (1, R), (1, G, -2), (1, R), (2, S)]
    melody(L, A + B, b, 0, sit, .15, .25, .35); melody(L, C, b, 24, sit, .13, .25, .35)
    melody(L, [(3, G + 12, -2), (1, R + 12), (2, S + 12), (2, D, 2)], b, 16, fl, .10, -.25, .6)
    melody(L, [(2, P), (1, D), (1, S + 12), (3, R + 12, -2), (1, S + 12)], b, 32, fl, .11, -.25, .6)
    melody(L, [(2, G + 12), (1, P + 12), (1, D + 12), (2, P + 12, 2), (1, G + 12), (1, R + 12), (2, G + 12, -2), (1, R + 12), (1, D), (4, S + 12, -3)], b, 40, fl, .115, -.25, .6)
    melody(L, C + E_, b, 32, sit, .085, .3, .35); melody(L, B, b, 48, sit, .08, .3, .35); melody(L, E_, b, 56, sit, .14, .25, .35)
    th = [("ge", 0, .8), ("na", 0, .5), ("te", 1, .35), ("na", 1.5, .4), ("tin", 2, .5), ("na", 3, .55), ("ge", 2.5, .5), ("te", 3.5, .3)]
    for bar in range(bars):
        for k, t, a in th:
            if bar < 2 and k in ("na", "te"): continue
            x = {"ge": lambda: ge(st(-10), .6, 1, 4), "na": lambda: na(st(12) * 1.0, .3), "tin": lambda: tin(st(12), .5), "te": lambda: te()}[k]()
            L.add(x, (bar * 4 + t) * b, a * .23, {"ge": -.12}.get(k, .15), .22)
        if bar % 4 == 3: [L.add(na(st(12), .2), (bar * 4 + 3 + i / 3) * b, .07 + .02 * i, .15, .2) for i in range(3)]
        if bar % 2 == 0: L.add(manjira(), bar * 4 * b, .022, .5, .6)
    return master(L.mix(2.6), -19)

def music_battle():
    b = 60 / 138; bars = 26; bars = 24; L = Loop(bars * 4 * b)  # raga Kirwani flavour
    Tt = bars * 4 * b; drone(L, Tt, b * 2, (S - 12, P - 12, S, S), .055)
    sit = lambda f, d_, bd: pluck(f, d_ * 1.4 + .18, .75, .6, bd, .995)
    riff = [(.5, S), (.5, S), (.25, R), (.25, g), (.5, R), (.5, S), (.5, N - 12), (.5, S), (.5, d - 12), (.5, P - 12), (.5, P - 12), (.25, d - 12), (.25, N - 12), (.5, S), (.5, R), (.5, g), (.5, R), (.5, N - 12)]
    rif2 = [(.5, m), (.5, m), (.25, P), (.25, d), (.5, P), (.5, m), (.5, g), (.5, m), (.5, g), (.5, R), (.5, R), (.25, g), (.25, m), (.5, g), (.5, R), (.5, S), (.5, N - 12), (.5, S)]
    for i in range(0, bars, 2): melody(L, rif2 if i % 8 == 6 else riff, b, i * 4, sit, .13, -.3, .15)
    lead1 = [(1.5, S + 12, -1), (.5, R + 12), (1, g + 12, -1), (1, R + 12), (1.5, S + 12), (.5, N), (2, d, 1), (1, P), (1, d), (1, N), (1, S + 12), (2, R + 12, -2), (2, S + 12)]
    lead2 = [(1, g + 12), (1, m + 12), (2, P + 12, -2), (1, d + 12), (.5, P + 12), (.5, m + 12), (2, g + 12, 2), (1, R + 12), (.5, g + 12), (.5, R + 12), (1, S + 12), (1, N), (4, S + 12, -1)]
    fl = lambda f, d_, bd: flute(f, d_ * .95, bd, .07)
    big = lambda f, d_, bd: pluck(f, d_ * 1.5 + .3, .7, .55, bd, .997)
    melody(L, lead1, b, 16, fl, .10, .25, .45); melody(L, lead2, b, 32, big, .16, .25, .35); melody(L, lead2, b, 48, fl, .10, .25, .45)
    melody(L, lead1, b, 64, big, .15, .25, .35); melody(L, lead2, b, 80, fl, .11, .25, .45); melody(L, lead2, b, 80, big, .10, -.1, .3)
    for i, root in enumerate((S, S, d - 12, P - 12, m - 12, S)): L.add(pad([st(root), st(root + 7), st(root + 12)], 17 * b), i * 16 * b, .06, 0, .4)
    for bar in range(bars):
        full = bar >= 4; o = bar * 4
        for t, a in ((0, 1), (1.5, .75), (2, .5), (2.75, .7), (3, .85)): L.add(dhol(st(-14), .5), (o + t) * b, .24 * a, -.05, .12)
        for i in range(8):
            if full: L.add(na(st(12), .16), (o + i / 2) * b, (.10 if i % 4 == 2 else .055), .3, .15)
            L.add(shaker(), (o + i / 2) * b, .05 + .03 * (i % 2), -.4, .1)
        for i in (.75, 1.75, 2.25, 3.25, 3.75):
            if full: L.add(te(), (o + i) * b, .07, .3, .12)
        L.add(stick(), (o + 1) * b, .16, .1, .25); L.add(stick(), (o + 3) * b, .16, .1, .25)
        if bar % 4 == 3:
            for i in range(6): L.add(tin(st(12 + (i % 3)), .2), (o + 2.5 + i / 4) * b, .09 + .012 * i, .3, .2)
        if bar % 4 == 0: L.add(manjira(1, 1.6, 1900), o * b, .05, .45, .5)
    return master(L.mix(1.5), -16.5)

def music_boss():
    b = 60 / 112; bars = 24; L = Loop(bars * 4 * b); Tt = bars * 4 * b  # raga Bhairav flavour, low and heavy
    drone(L, Tt, b * 2, (S - 24, S - 12, P - 24, S - 12), .10)
    low = lambda f, d_, bd: pluck(f, d_ * 1.6 + .3, .55, .8, bd, .997)
    riff = [(1, S - 12), (.5, S - 12), (.5, r - 12, -1), (1, S - 12), (.5, G - 12), (.5, r - 12), (1, S - 12), (.5, N - 24), (.5, S - 12), (1, d - 24, 1), (1, P - 24)]
    rif2 = [(1, m - 12), (.5, m - 12), (.5, P - 12), (1, d - 12, 1), (.5, P - 12), (.5, m - 12), (1, G - 12), (.5, m - 12), (.5, G - 12), (1, r - 12, 1), (1, S - 12)]
    for i in range(0, bars, 2): melody(L, rif2 if i % 8 >= 6 else riff, b, i * 4, low, .20, -.15, .15)
    lead = [(2, S + 12, -1), (1, r + 12, -1), (1, S + 12), (3, d, 1), (1, P), (1, m), (1, P), (2, d, 1), (1, N), (.5, r + 12), (.5, S + 12), (2, S + 12)]
    big = lambda f, d_, bd: pluck(f, d_ * 1.5 + .4, .7, .6, bd, .997)
    fl = lambda f, d_, bd: flute(f, d_ * .96, bd, .09)
    melody(L, lead, b, 16, big, .15, .3, .4); melody(L, lead, b, 48, fl, .11, .25, .5); melody(L, lead, b, 80, big, .14, .3, .4); melody(L, lead, b, 80, fl, .08, -.25, .5)
    for at, f in ((0, S), (32, S), (64, P - 12)): L.add(conch(st(f), 6.5 * b, .9), at * b, .13, .1, .6)
    for i, root in enumerate((S, r, d - 12, S, m - 12, S)): L.add(pad([st(root - 12), st(root - 5), st(root)], 17 * b), i * 16 * b, .09, 0, .4)
    for bar in range(bars):
        o = bar * 4
        for t, a in ((0, 1), (.75, .6), (1.5, .8), (2.5, .9), (3.5, .55)):
            L.add(dhol(st(-19), .9, 1, 2.8), (o + t) * b, .30 * a, 0, .22)
            L.add(dhol(st(-12), .35), (o + t) * b, .10 * a, .25, .2)
        for i in range(16):
            a = (1, .35, .55, .35)[i % 4]
            if bar % 8 >= 2: L.add(te(1, .07, 900) if i % 4 else na(st(7), .2), (o + i / 4) * b, .075 * a, .35, .12)
        L.add(stick(), (o + 2) * b, .22, -.1, .4); L.add(shaker(1, .16), (o + 1) * b, .07, -.4, .2); L.add(shaker(1, .16), (o + 3) * b, .07, -.4, .2)
        if bar % 4 == 3:
            for i in range(8): L.add(dhol(st(-12 + i // 2), .3), (o + 2 + i / 4) * b, .08 + .014 * i, -.3 + .08 * i, .2)
        if bar % 4 == 0: L.add(bell(st(-5), 4.0, k=.9), o * b, .09, -.4, .5)
    return master(L.mix(2.2), -16)

# ---------- sfx ----------
def whoosh(dur, f0, f1, q=.5):
    t = T(dur); x = np.zeros(len(t)); segs = 24; N0 = noise(len(t))
    for i in range(segs):
        c = f0 * (f1 / f0) ** (i / (segs - 1)); w = np.clip(1 - np.abs(t / dur * (segs - 1) - i), 0, 1)
        if w.any(): x += band(N0, c * (1 - q), c * (1 + q)) * w
    return x * np.sin(np.pi * np.clip(t / dur, 0, 1)) ** 1.2 * 2

def spark(dur, lo=1500, hi=5000, count=14, seed_scale=(0, 2, 4, 7, 9)):
    out = []
    for i in range(count):
        f = st(rng.choice(seed_scale) + 12 * rng.integers(3, 5)); out.append((dur * .7 * i / count, bell(f, .5, k=6), .35 * (1 - i / count * .6)))
    return seq(*out)

def rising(notes, gap, dur=.8, k=4, oct_=2): return [(i * gap, bell(st(x + 12 * oct_), dur, k=k), .7) for i, x in enumerate(notes)]

SFX = {
    "tap": (-9, lambda: seq((0, te(.7, .07, 900), 1), (0, tin(620, .10), .5))),
    "buy": (-5, lambda: reverb(seq((0, na(415, .25), .7), (.05, bell(1760, .35, k=9), .4), (.11, bell(2349, .4, k=8), .45)), .6, .2, .2)),
    "sell": (-5, lambda: reverb(seq((0, bell(2349, .3, k=10), .4), (.07, bell(1760, .3, k=9), .4), (.14, bell(1318, .4, k=8), .45), (0, ge(90, .3, 1, -4), .5)), .6, .2, .2)),
    "reroll": (-6, lambda: seq(*[(i * .045, te(1, .07, 800 + 160 * i), .55 + .06 * i) for i in range(6)], (.28, na(466, .25), .8))),
    "level_up": (-3, lambda: reverb(seq(*rising((S, G, P, S + 12), .10, .9), (.4, bell(st(28), 1.2, k=3), .5), (0, ge(82, .5), .6)), 1.2, .35, .5)),
    "merge": (-3, lambda: reverb(seq((0, whoosh(.45, 500, 5000), .5), *[(t + .22, s_, a) for t, s_, a in rising((P, S + 12, G + 12, P + 12), .07, 1.0, 3.5)], (.3, dhol(70, .5), .5), (.42, spark(.6), .4)), 1.3, .4, .5)),
    "drag": (-12, lambda: seq((0, whoosh(.14, 500, 1400), .6), (0, tin(520, .12), .5))),
    "drop": (-7, lambda: seq((0, ge(110, .22, 1, -3), 1), (0, te(.6, .06, 700), 1))),
    "deny": (-8, lambda: seq((0, tin(208, .16), .9), (.11, tin(196, .22), 1), (0, te(.4), 1))),
    "battle_start": (-2, lambda: reverb(seq((0, conch(st(7), 1.7, .45), .8), (0, dhol(58, .8), .8), (.55, dhol(58, .6), .5), (.75, dhol(64, .6), .6), (.95, dhol(58, .9), 1), (.95, manjira(1, 1.2, 1700), .3)), 1.6, .35, .6)),
    "swing": (-10, lambda: whoosh(.20, 2600, 700, .6)),
    "hit_blade": (-6, lambda: seq((0, bell(1870, .22, ((1, 1, 1), (1.47, .8, 1.2), (2.09, .7, 1.5), (2.86, .5, 2), (3.7, .4, 2.4)), 16), .7), (0, te(1, .06, 2400), .9))),
    "hit_mace": (-4, lambda: seq((0, dhol(74, .35, 1, 3), 1), (0, te(1, .08, 600), .9))),
    "arrow": (-9, lambda: seq((0, pluck(196, .16, .9, .3, None, .95), .7), (.01, whoosh(.18, 3800, 1600, .5), .7))),
    "astra": (-4, lambda: reverb(seq((0, whoosh(.55, 400, 4200, .5), .7), (.08, spark(.6, count=10), .8), (.0, conch(st(12), .7, .3), .35)), 1.0, .4, .4)),
    "fire": (-5, lambda: seq((0, whoosh(.55, 900, 260, .8), 1), (0, band(noise(int(.6 * SR)), 1500, 7000) * (noise(int(.6 * SR)) > .985) * np.exp(-T(.6) * 5) * 6, .5), (0, dhol(60, .45), .5))),
    "stun": (-7, lambda: seq((0, tin(330, .2), .6), *[(.05 + i * .07, bell(1480 * (1.06 if i % 2 else 1), .3, k=9), .5 - .08 * i) for i in range(5)])),
    "heal": (-6, lambda: reverb(seq((0, flute(st(24), .5, [(0, -5), (.25, 0), (9, 0)], .1), .35), *[(t, s_, a * .6) for t, s_, a in rising((G, P, D, S + 12), .09, .8, 4.5, 3)]), 1.2, .45, .4)),
    "shield": (-6, lambda: reverb(seq((0, bell(622, .8, k=5), .8), (.02, bell(933, .7, k=6), .5), (0, dhol(95, .25), .5)), .9, .3, .3)),
    "defeat": (-7, lambda: reverb(seq((0, flute(st(19), .8, [(0, 0), (.6, -7), (9, -7)], .16), .4), (0, spark(.7, count=8)[::1], .4), (0, whoosh(.7, 700, 2600), .4)), 1.2, .45, .4)),
    "victory": (-2, lambda: reverb(seq((0, conch(st(12), 1.1, .25), .5), (.9, conch(st(19), 1.7, .3), .55), *[(i * .15, na(554, .25), .55) for i in range(6)], *[(.9 + i * .1, na(554, .2), .4) for i in range(6)], (0, dhol(62, .6), .8), (.45, dhol(62, .6), .7), (.9, dhol(62, .9), 1), *[(t + .9, pluck(st(x + 12), 1.1, .7, .5), .5) for t, x in ((0, S), (.12, G), (.24, P), (.36, S + 12))], (.9, manjira(1, 1.6, 1900), .3), (1.5, dhol(62, .9), .9)), 1.6, .35, .7)),
    "lose": (-3, lambda: reverb(seq((0, pluck(st(12), 1.3, .5, .5, [(0, 0), (.3, -1), (9, -1)]), .7), (.5, pluck(st(8), 1.3, .5, .5), .7), (1.0, pluck(st(1), 1.6, .5, .6, [(0, 1), (.4, 0), (9, 0)]), .8), (1.0, tanpura(st(-12), 1.9), .6), (0, dhol(52, .9), .6), (1.0, dhol(48, 1.1), .8)), 1.8, .4, .6)),
    "blessing": (-3, lambda: reverb(seq((0, pad([st(12), st(19), st(24)], 2.8), .5), (0, bell(st(12), 2.6, k=1.3), .7), *[(t + .25, s_, a * .5) for t, s_, a in rising((S, R, G, P, D, S + 12), .13, 1.2, 3, 2)], (.9, spark(1.0), .3)), 2.0, .45, .8)),
    "coin": (-9, lambda: seq((0, bell(2637, .10, k=14), .6), (.05, bell(3520, .3, k=11), .7))),
}

def write_wav(path, x):
    x = np.atleast_2d(x); q = np.round(np.clip(x, -1, 1).T * 32767).astype("<i2")
    with wave.open(path, "wb") as w: w.setnchannels(x.shape[0]); w.setsampwidth(2); w.setframerate(SR); w.writeframes(q.tobytes())

def main():
    os.makedirs(OUT, exist_ok=True)
    for name, (peak, fn) in SFX.items():
        if ONLY and name not in ONLY: continue
        x = fn(); x = fade(x - x.mean(), .0008, .02); write_wav(f"{OUT}/{name}.wav", x / np.abs(x).max() * db(peak))
    for fn in (music_prep, music_battle, music_boss):
        if ONLY and fn.__name__ not in ONLY: continue
        tmp = f"{OUT}/.{fn.__name__}.wav"; write_wav(tmp, fn())
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", tmp, "-c:a", "libvorbis", "-q:a", "3.5", f"{OUT}/{fn.__name__}.ogg"], check=True)
        os.remove(tmp)

if __name__ == "__main__": main()
