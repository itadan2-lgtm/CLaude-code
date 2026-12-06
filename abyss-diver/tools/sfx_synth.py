#!/usr/bin/env python3
"""Synthesise Abyss Diver's placeholder sound effects into assets/sfx/*.wav.

Everything is generated from sine waves, noise and envelopes, so there are no licences
to track and anyone can tweak a sound and rerun:  python3 tools/sfx_synth.py
Underwater rule of thumb: soft attacks, low-passed tops, a little bubble on top.
"""
import os
import wave

import numpy as np

RATE = 22050
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "sfx")
rng = np.random.default_rng(7)


def t_of(dur):
    return np.arange(int(RATE * dur)) / RATE


def env(n, attack=0.005, decay=0.1, curve=4.0):
    t = np.arange(n) / RATE
    a = np.clip(t / max(attack, 1e-4), 0, 1)
    d = np.exp(-np.maximum(t - attack, 0) * curve / max(decay, 1e-4))
    return a * d


def sweep(f0, f1, dur, shape=np.sin):
    t = t_of(dur)
    f = np.geomspace(f0, f1, len(t))
    return shape(2 * np.pi * np.cumsum(f) / RATE)


def lowpass(x, cutoff):
    a = np.exp(-2 * np.pi * cutoff / RATE)
    y = np.empty_like(x)
    acc = 0.0
    for i, v in enumerate(x):
        acc = (1 - a) * v + a * acc
        y[i] = acc
    return y


def noise(dur):
    return rng.uniform(-1, 1, int(RATE * dur))


def bubble(dur=0.06, f=900.0):
    t = t_of(dur)
    return np.sin(2 * np.pi * f * (1 + 2.5 * t / dur) * t) * env(len(t), 0.002, dur * 0.6)


def mix(*parts):
    n = max(len(p) for p in parts)
    out = np.zeros(n)
    for p in parts:
        out[: len(p)] += p
    return out


def pad(x, before=0.0):
    return np.concatenate([np.zeros(int(RATE * before)), x])


def save(name, x, peak=0.9):
    x = x / (np.max(np.abs(x)) + 1e-9) * peak
    data = (x * 32767).astype(np.int16)
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(data.tobytes())


def bell(f, dur, partials=((1, 1.0), (2.76, 0.35), (5.4, 0.12))):
    t = t_of(dur)
    return sum(a * np.sin(2 * np.pi * f * r * t) * env(len(t), 0.002, dur / (1 + r * 0.6)) for r, a in partials)


def main():
    os.makedirs(OUT, exist_ok=True)
    # Harpoon shot: soft "thwip" (falling sine + breathy noise)
    d = 0.11
    save("shot", mix(sweep(1100, 320, d) * env(int(RATE * d), 0.002, 0.07),
                     lowpass(noise(d), 2500) * env(int(RATE * d), 0.001, 0.03) * 0.5), 0.6)
    # Rail beam: longer, brighter zap
    d = 0.28
    save("rail", mix(sweep(2400, 500, d) * env(int(RATE * d), 0.002, 0.2),
                     sweep(1200, 250, d, lambda p: np.sign(np.sin(p))) * 0.25 * env(int(RATE * d), 0.002, 0.15)), 0.7)
    # Sonar: the classic ping, a pure tone with a long tail
    d = 0.6
    save("sonar", lowpass(bell(1480, d, ((1, 1.0), (2.0, 0.15))), 4000), 0.55)
    # Hit tick: tiny and quiet, it plays a lot
    d = 0.04
    save("hit", mix(np.sin(2 * np.pi * 1300 * t_of(d)) * env(int(RATE * d), 0.001, 0.015),
                    noise(d) * env(int(RATE * d), 0.001, 0.008) * 0.4), 0.5)
    # Crit: metallic ping
    d = 0.18
    save("crit", mix(bell(1900, d), noise(0.02) * 0.3), 0.75)
    # Kill: bubbly pop
    d = 0.12
    save("kill", mix(sweep(280, 900, d) * env(int(RATE * d), 0.002, 0.05), pad(bubble(0.05, 1200), 0.03) * 0.5), 0.6)
    # Pearl: glassy blip, pitched up at runtime as pickups chain
    d = 0.12
    save("pearl", bell(1046, d, ((1, 1.0), (3.0, 0.2))), 0.5)
    # Hurt: low muffled thud
    d = 0.3
    save("hurt", mix(sweep(140, 45, d) * env(int(RATE * d), 0.003, 0.15),
                     lowpass(noise(d), 600) * env(int(RATE * d), 0.002, 0.08) * 0.8), 0.9)
    # Level up: rising bell arpeggio
    notes = [523.25, 659.25, 783.99, 1046.5]
    save("levelup", mix(*[pad(bell(f, 0.5), i * 0.07) for i, f in enumerate(notes)]), 0.7)
    # Boss warning: two low horn swells with tremolo
    d = 1.4
    t = t_of(d)
    horn = lambda f: lowpass(np.sign(np.sin(2 * np.pi * f * t)) * 0.6 + np.sin(2 * np.pi * f * 2 * t) * 0.3, 700)
    swell = np.sin(np.pi * np.clip(t / d, 0, 1)) ** 1.5 * (0.8 + 0.2 * np.sin(2 * np.pi * 5 * t))
    save("warning", mix(horn(98) * swell, pad(horn(73.4) * swell, 0.5) * 0.9), 0.8)
    # Slam: deep boom with rumble
    d = 0.7
    save("slam", mix(sweep(90, 35, d) * env(int(RATE * d), 0.004, 0.4),
                     lowpass(noise(d), 300) * env(int(RATE * d), 0.003, 0.3) * 1.2), 0.95)
    # Enemy orb: wobbly bloop
    d = 0.14
    t = t_of(d)
    save("orb", np.sin(2 * np.pi * (420 - 900 * t) * t + 3 * np.sin(2 * np.pi * 30 * t)) * env(len(t), 0.004, 0.08), 0.4)
    # Chest reel tick and prize ding
    d = 0.035
    save("tick", mix(lowpass(noise(d), 3000), np.sin(2 * np.pi * 2200 * t_of(d)) * 0.5) * env(int(RATE * d), 0.001, 0.01), 0.5)
    save("ding", mix(bell(1318.5, 0.9), pad(bell(1975.5, 0.8), 0.06) * 0.7), 0.75)
    # UI click
    d = 0.05
    save("click", mix(np.sin(2 * np.pi * 900 * t_of(d)), lowpass(noise(d), 1800) * 0.4) * env(int(RATE * d), 0.001, 0.012), 0.45)
    # Revive: rising shimmer
    d = 0.8
    save("revive", mix(sweep(300, 1500, d) * env(int(RATE * d), 0.2, 0.6, 2.0),
                       *[pad(bubble(0.07, 700 + 200 * i), 0.08 * i) * 0.4 for i in range(8)]), 0.7)
    # Boss down / victory: major chord swell
    d = 2.2
    t = t_of(d)
    chord = sum(np.sin(2 * np.pi * f * t) for f in (261.6, 329.6, 392.0, 523.3))
    save("victory", lowpass(chord * np.sin(np.pi * np.clip(t / d, 0, 1)) ** 0.8, 2500), 0.7)
    d = 0.9
    save("boom", mix(sweep(120, 30, d) * env(int(RATE * d), 0.003, 0.5), lowpass(noise(d), 500) * env(int(RATE * d), 0.002, 0.4),
                     pad(bell(784, 0.5) * 0.3, 0.1)), 0.9)
    # Ambient loop (12 s): low drone, slow swell, distant bubbles. Every LFO divides 12 s.
    d = 12.0
    t = t_of(d)
    drone = (np.sin(2 * np.pi * 55 * t) * (0.6 + 0.4 * np.sin(2 * np.pi * t / 6))
             + np.sin(2 * np.pi * 82.5 * t) * (0.4 + 0.3 * np.sin(2 * np.pi * t / 4 + 1))
             + np.sin(2 * np.pi * 110.25 * t) * 0.15)
    brown = np.cumsum(rng.uniform(-1, 1, len(t)))
    brown = lowpass(brown - np.linspace(brown[0], brown[-1], len(t)), 200)
    brown = brown / np.max(np.abs(brown)) * (0.5 + 0.3 * np.sin(2 * np.pi * t / 3))
    amb = drone * 0.7 + brown * 0.5
    for _ in range(10):
        at = rng.uniform(0.2, d - 0.3)
        b = bubble(rng.uniform(0.04, 0.09), rng.uniform(500, 1400)) * rng.uniform(0.05, 0.15)
        i = int(at * RATE)
        amb[i: i + len(b)] += b
    save("ambient", amb, 0.5)


if __name__ == "__main__":
    main()
