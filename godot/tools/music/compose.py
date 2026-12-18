#!/usr/bin/env python3
"""Compose Bob's chapter music: one short, seamless loop per chapter.

Everything here is original and generated from code (no samples, no
recordings), so the tracks are ours to license: CC0, see
godot/music/LICENSE.md. Re-running this script with the same numpy
gives the same audio; the .ogg files are committed so the game build never
needs numpy or ffmpeg. godot/music/ has a .gdignore: Godot never imports
the tracks, so they stay out of bob.pck.

    python3 godot/tools/music/compose.py            # all tracks
    python3 godot/tools/music/compose.py ch3_energy  # one track

Needs numpy and ffmpeg with libvorbis. Output: godot/music/<id>.ogg
(mono, 32 kHz, Vorbis q0: small enough to fetch lazily on a phone).
"""
from __future__ import annotations

import subprocess
import sys
import tempfile
import wave
from pathlib import Path

import numpy as np

RATE = 32000
OUT = Path(__file__).resolve().parents[2] / "music"
NOTE_NAMES = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}


def midi(name: str) -> int:
    """'C4' -> 60, 'F#3' -> 54, 'Bb2' -> 46."""
    n = NOTE_NAMES[name[0]]
    rest = name[1:]
    while rest and rest[0] in "#b":
        n += 1 if rest[0] == "#" else -1
        rest = rest[1:]
    return n + 12 * (int(rest) + 1)


def hz(m: float) -> float:
    return 440.0 * 2.0 ** ((m - 69) / 12.0)


# ── Instruments: each returns a mono float array for one note ─────────────

def _env(n: int, attack: float, decay: float) -> np.ndarray:
    t = np.arange(n) / RATE
    a = np.clip(t / max(attack, 1e-4), 0.0, 1.0)
    return a * np.exp(-t / decay)


def kalimba(f: float, dur: float, vel: float) -> np.ndarray:
    n = int((dur + 1.6) * RATE)
    t = np.arange(n) / RATE
    tone = (np.sin(2 * np.pi * f * t)
            + 0.35 * np.sin(2 * np.pi * f * 2.0 * t) * np.exp(-t * 6)
            + 0.18 * np.sin(2 * np.pi * f * 5.4 * t) * np.exp(-t * 18))  # metal tine overtone
    return tone * _env(n, 0.004, 0.55) * vel


def pluck(f: float, dur: float, vel: float) -> np.ndarray:
    """A short, bright, rounded pluck (marimba-ish)."""
    n = int((dur + 0.5) * RATE)
    t = np.arange(n) / RATE
    tone = np.sin(2 * np.pi * f * t) + 0.5 * np.sin(2 * np.pi * f * 4.0 * t) * np.exp(-t * 30)
    return tone * _env(n, 0.002, 0.16) * vel


def bell(f: float, dur: float, vel: float) -> np.ndarray:
    n = int((dur + 2.5) * RATE)
    t = np.arange(n) / RATE
    tone = (np.sin(2 * np.pi * f * t) + 0.4 * np.sin(2 * np.pi * f * 2.76 * t) * np.exp(-t * 2.5)
            + 0.2 * np.sin(2 * np.pi * f * 5.4 * t) * np.exp(-t * 5))
    return tone * _env(n, 0.003, 1.1) * vel


def pad(f: float, dur: float, vel: float) -> np.ndarray:
    """Soft chord pad: detuned sines with a slow swell and release."""
    rel = 1.2
    n = int((dur + rel) * RATE)
    t = np.arange(n) / RATE
    tone = np.zeros(n)
    for det, amp in ((-0.06, 1.0), (0.0, 0.8), (0.07, 1.0), (12.0, 0.18)):
        ff = f * 2 ** (det / 12.0)
        tone += amp * np.sin(2 * np.pi * ff * t + det * 7.0)
    swell = np.clip(t / 0.9, 0.0, 1.0)
    release = np.clip((dur + rel - t) / rel, 0.0, 1.0)
    return tone * swell * release * vel * 0.35


def bass(f: float, dur: float, vel: float) -> np.ndarray:
    n = int((dur + 0.2) * RATE)
    t = np.arange(n) / RATE
    tone = np.sin(2 * np.pi * f * t) + 0.3 * np.sin(2 * np.pi * f * 2 * t) + 0.12 * np.sin(2 * np.pi * f * 3 * t)
    body = np.clip(t / 0.01, 0.0, 1.0) * np.exp(-t / max(dur * 0.9, 0.08))
    release = np.clip((dur + 0.2 - t) / 0.2, 0.0, 1.0)
    return tone * body * release * vel


def boing_bass(f: float, dur: float, vel: float) -> np.ndarray:
    """Bass that bends up into the note: a little springy."""
    n = int((dur + 0.15) * RATE)
    t = np.arange(n) / RATE
    bend = f * (1.0 - 0.25 * np.exp(-t * 28))
    phase = 2 * np.pi * np.cumsum(bend) / RATE
    tone = np.sin(phase) + 0.25 * np.sin(2 * phase)
    return tone * _env(n, 0.006, max(dur * 0.7, 0.1)) * vel


def kick(_f: float, _dur: float, vel: float) -> np.ndarray:
    n = int(0.35 * RATE)
    t = np.arange(n) / RATE
    f = 45 + 90 * np.exp(-t * 30)
    return np.sin(2 * np.pi * np.cumsum(f) / RATE) * np.exp(-t * 11) * vel


def _noise(n: int, seed: int) -> np.ndarray:
    return np.random.default_rng(seed).uniform(-1.0, 1.0, n)


def hat(_f: float, _dur: float, vel: float) -> np.ndarray:
    n = int(0.06 * RATE)
    noise = np.diff(_noise(n + 1, 7))  # first difference = crude high-pass
    return noise * np.exp(-np.arange(n) / RATE * 70) * vel * 0.5


def shaker(_f: float, _dur: float, vel: float) -> np.ndarray:
    n = int(0.09 * RATE)
    t = np.arange(n) / RATE
    noise = np.diff(_noise(n + 1, 11))
    return noise * np.clip(t / 0.02, 0, 1) * np.exp(-t * 45) * vel * 0.35


def clap(_f: float, _dur: float, vel: float) -> np.ndarray:
    n = int(0.25 * RATE)
    t = np.arange(n) / RATE
    noise = np.diff(_noise(n + 1, 3))
    bursts = sum(np.exp(-np.clip(t - d, 0, None) * 120) * (t >= d) for d in (0.0, 0.011, 0.023))
    return noise * (bursts * 0.5 + np.exp(-t * 18) * 0.5) * vel * 0.5


def vibes(f: float, dur: float, vel: float) -> np.ndarray:
    """Vibraphone: a soft bar tone with a slow tremolo."""
    n = int((dur + 1.2) * RATE)
    t = np.arange(n) / RATE
    tone = np.sin(2 * np.pi * f * t) + 0.25 * np.sin(2 * np.pi * f * 4.0 * t) * np.exp(-t * 8)
    trem = 1.0 - 0.25 * (0.5 + 0.5 * np.sin(2 * np.pi * 5.5 * t))
    return tone * trem * _env(n, 0.004, 0.9) * vel


def brush(_f: float, _dur: float, vel: float) -> np.ndarray:
    """A brush swept on a snare: noise that swells in and fades."""
    n = int(0.22 * RATE)
    t = np.arange(n) / RATE
    noise = np.convolve(_noise(n, 13), np.ones(3) / 3, mode="same")
    return noise * np.clip(t / 0.03, 0, 1) * np.exp(-t * 16) * vel * 0.5


INSTRUMENTS = {"vibes": vibes, "brush": brush, "kalimba": kalimba, "pluck": pluck, "bell": bell, "pad": pad, "bass": bass,
               "boing": boing_bass, "kick": kick, "hat": hat, "shaker": shaker, "clap": clap}


# ── Mixing helpers ────────────────────────────────────────────────────────

def render(events, length_s: float, sends: dict[str, float], reverb_s: float, delay=None) -> np.ndarray:
    """Mix (start_s, dur_s, midi, instrument, vel) events into a loop.

    Everything that rings past the end wraps round to the start, and the
    reverb is a circular convolution, so the loop has no seam.
    """
    n = int(round(length_s * RATE))
    dry = np.zeros(n)
    wet_in = np.zeros(n)
    echo_in = np.zeros(n)
    for start, dur, m, inst, vel in events:
        note = INSTRUMENTS[inst](hz(m) if m else 0.0, dur, vel)
        i0 = int(round(start * RATE)) % n
        idx = (i0 + np.arange(note.size)) % n
        np.add.at(dry, idx, note)
        np.add.at(wet_in, idx, note * sends.get(inst, 0.0))
        if delay and inst in delay["insts"]:
            np.add.at(echo_in, idx, note)
    out = dry
    if delay:
        # Feedback echo, circular: a few decaying taps.
        step = int(round(delay["time"] * RATE))
        for k in range(1, 6):
            out = out + np.roll(echo_in, step * k) * delay["feedback"] ** k
            wet_in = wet_in + np.roll(echo_in, step * k) * delay["feedback"] ** k * 0.5
    # Reverb: exponentially decaying noise impulse response, low-passed.
    ir_n = min(n, int(reverb_s * RATE))
    t = np.arange(ir_n) / RATE
    ir = _noise(ir_n, 5) * np.exp(-t * 6.9 / reverb_s)
    ir = np.convolve(ir, np.ones(6) / 6, mode="same")
    ir[: int(0.012 * RATE)] *= np.linspace(0, 1, int(0.012 * RATE))
    ir /= np.sqrt(np.sum(ir ** 2)) + 1e-9
    wet = np.real(np.fft.ifft(np.fft.fft(wet_in) * np.fft.fft(ir, n)))
    out = out + wet * 0.55
    # Gentle low-pass to take the edge off, then normalise with headroom.
    out = np.real(np.fft.ifft(np.fft.fft(out) * _lowpass_response(n, 7000.0)))
    out = np.tanh(out / (np.max(np.abs(out)) + 1e-9) * 1.3) / np.tanh(1.3)
    return out * 0.6


def _lowpass_response(n: int, cutoff: float) -> np.ndarray:
    freqs = np.abs(np.fft.fftfreq(n, 1.0 / RATE))
    return 1.0 / np.sqrt(1.0 + (freqs / cutoff) ** 4)


def chord(names: str) -> list[int]:
    return [midi(x) for x in names.split()]


# ── The tracks ────────────────────────────────────────────────────────────

def track_ch1_line():
    """Life on a Line: sparse, curious kalimba over a soft pad. 84 bpm, C major."""
    bpm = 84
    beat = 60.0 / bpm
    prog = [chord("C3 E3 G3 B3"), chord("A2 C3 E3 G3"), chord("F2 A2 C3 E3"), chord("G2 B2 D3 E3")]
    melody = [  # (beat in the 4-bar phrase, note, length in beats)
        (0, "E5", 1), (1.5, "G5", 0.5), (2, "A5", 1.5), (4, "G5", 1), (5, "E5", 1), (6, "C5", 2),
        (8, "D5", 1), (9.5, "E5", 0.5), (10, "G5", 1), (11, "A5", 1), (12, "G5", 3),
        (16, "E5", 1), (17, "D5", 0.5), (17.5, "C5", 0.5), (18, "A4", 2), (20, "C5", 1), (21, "D5", 1),
        (22, "E5", 2), (24, "D5", 1.5), (25.5, "C5", 0.5), (26, "D5", 1), (27, "G4", 1), (28, "C5", 3)]
    ev = []
    for rep in range(2):
        off = rep * 32
        for i, ch in enumerate(prog * 2):
            b = off + i * 4
            if i % 2 == 0:
                for m in ch:
                    ev.append((b * beat, 8 * beat - 0.2, m + 12, "pad", 0.5))
            ev.append((b * beat, 1.8 * beat, ch[0] - 12 + 12, "bass", 0.55))
            ev.append(((b + 2.5) * beat, 1.2 * beat, ch[0] + 12 - 12, "bass", 0.35))
        for b, n, d in melody:
            # The second time round, every other note jumps up an octave: same tune, more curious.
            m = midi(n) + (12 if rep == 1 and int(b) % 4 == 2 else 0)
            ev.append(((off + b) * beat, d * beat, m, "kalimba", 0.42))
        for b in range(32):
            if b % 2 == 1:
                ev.append(((off + b + 0.5) * beat, 0.1, 0, "shaker", 0.18))
    return render(ev, 64 * beat, {"pad": 0.6, "kalimba": 0.5, "bass": 0.1, "shaker": 0.2}, 2.4,
                  delay={"time": beat * 0.75, "feedback": 0.32, "insts": {"kalimba"}})


def track_ch2_up():
    """Up Is a Thing: a bouncier groove, plucks and a hopping bass. 100 bpm, D dorian."""
    bpm = 100
    beat = 60.0 / bpm
    prog = [chord("D3 F3 A3 C4 E4"), chord("G2 B2 E3 F3 A3"), chord("D3 F3 A3 C4 E4"), chord("C3 E3 G3 B3 D4")]
    arp = [0, 2, 1, 3, 2, 4, 3, 1]
    hook = [(0, "A4", 0.5), (0.75, "C5", 0.5), (1.5, "D5", 1), (3, "E5", 0.5), (3.5, "D5", 0.5),
            (4, "C5", 1), (5, "A4", 1.5), (8, "F5", 0.5), (8.75, "E5", 0.5), (9.5, "D5", 1), (11, "C5", 0.5),
            (11.5, "A4", 0.5), (12, "D5", 2.5)]
    ev = []
    for bar in range(16):
        ch = prog[(bar // 2) % 4]
        b0 = bar * 4
        if bar % 2 == 0:
            for m in ch[:4]:
                ev.append((b0 * beat, 8 * beat - 0.2, m + 12, "pad", 0.3))
        for k in range(8):
            ev.append(((b0 + k * 0.5) * beat, 0.4 * beat, ch[arp[k] % len(ch)] + 12, "pluck", 0.22 + 0.06 * (k % 2 == 0)))
        root = ch[0] - 12
        for b, m, d in ((0, root, 0.75), (1.5, root, 0.4), (2, root + 7, 0.75), (3, root + 12, 0.4), (3.5, root + 10, 0.4)):
            ev.append(((b0 + b) * beat, d * beat, m, "bass", 0.55))
        for b in (0, 2):
            ev.append(((b0 + b) * beat, 0.2, 0, "kick", 0.55))
        for b in range(4):
            ev.append(((b0 + b + 0.5) * beat, 0.05, 0, "hat", 0.22))
    for rep in range(4):
        if rep in (1, 3):
            for b, n, d in hook:
                ev.append(((rep * 16 + b) * beat, d * beat, midi(n), "kalimba", 0.4))
    return render(ev, 64 * beat, {"pad": 0.5, "pluck": 0.35, "kalimba": 0.45, "hat": 0.1}, 1.8,
                  delay={"time": beat * 0.5, "feedback": 0.25, "insts": {"kalimba"}})


def track_ch3_energy():
    """Bob Keeps a Budget: springy and playful, boing bass and claps. 112 bpm, F major."""
    bpm = 112
    beat = 60.0 / bpm
    prog = [chord("F3 A3 C4 E4"), chord("D3 F3 A3 C4"), chord("Bb2 D3 F3 A3"), chord("C3 E3 G3 Bb3")]
    tune = [(0, "C5", 0.5), (0.5, "F5", 0.5), (1, "A5", 0.5), (1.5, "G5", 0.5), (2, "F5", 1), (3.5, "C5", 0.5),
            (4, "D5", 0.5), (4.5, "F5", 0.5), (5, "A5", 1), (6, "C6", 1.5), (8, "Bb5", 0.5), (8.5, "A5", 0.5),
            (9, "G5", 0.5), (9.5, "F5", 0.5), (10, "D5", 1), (12, "E5", 0.5), (12.5, "G5", 0.5), (13, "C6", 1),
            (14, "Bb5", 0.5), (14.5, "G5", 1.5)]
    ev = []
    for bar in range(16):
        ch = prog[bar % 4]
        b0 = bar * 4
        for m in ch:
            ev.append((b0 * beat, 4 * beat - 0.15, m + 12, "pad", 0.22))
        root = ch[0] - 12
        for b, m in ((0, root), (0.75, root), (1.5, root + 12), (2, root + 7), (3, root + 12), (3.5, root + 7)):
            ev.append(((b0 + b) * beat, 0.35 * beat, m, "boing", 0.6))
        for k in range(4):
            # Off-beat chord stabs, like a spring that won't sit still.
            ev.append(((b0 + k + 0.5) * beat, 0.25 * beat, ch[1] + 12, "pluck", 0.2))
            ev.append(((b0 + k + 0.5) * beat, 0.25 * beat, ch[3] + 12, "pluck", 0.16))
        ev.append((b0 * beat, 0.2, 0, "kick", 0.6))
        ev.append(((b0 + 2) * beat, 0.2, 0, "kick", 0.5))
        for b in (1, 3):
            ev.append(((b0 + b) * beat, 0.2, 0, "clap", 0.45))
        for b in range(8):
            ev.append(((b0 + b * 0.5) * beat, 0.05, 0, "hat", 0.14 + 0.08 * (b % 2)))
    for rep in range(4):
        if rep != 0:
            for b, n, d in tune:
                ev.append(((rep * 16 + b) * beat, d * beat, midi(n), "kalimba" if rep != 2 else "bell", 0.4))
    return render(ev, 64 * beat, {"pad": 0.5, "kalimba": 0.4, "bell": 0.6, "pluck": 0.25, "clap": 0.25}, 1.6,
                  delay={"time": beat * 0.75, "feedback": 0.22, "insts": {"bell", "kalimba"}})


def track_ch4_fields():
    """Pulled From Everywhere: wide and floaty, bells orbiting over a deep pad. 76 bpm, A minor."""
    bpm = 76
    beat = 60.0 / bpm
    prog = [chord("A2 E3 B3 C4"), chord("F2 C3 E3 B3"), chord("C3 G3 B3 E4"), chord("E2 B2 D3 G3")]
    ev = []
    pattern = [0, 1, 2, 3, 2, 1, 3, 2]
    for bar in range(16):
        ch = prog[(bar // 2) % 4]
        b0 = bar * 4
        if bar % 2 == 0:
            for m in ch:
                ev.append((b0 * beat, 8 * beat, m + 12, "pad", 0.55))
            ev.append((b0 * beat, 7.5 * beat, ch[0] - 12, "bass", 0.5))
        for k in range(8):
            # An arpeggio that circles the chord, like something in orbit.
            octave = 24 if (bar + k) % 5 else 36
            ev.append(((b0 + k * 0.5) * beat, 0.45 * beat, ch[pattern[k]] + octave, "bell", 0.13 + 0.05 * (k == 0)))
    motif = [(0, "E5", 2), (2, "B4", 1), (3, "C5", 1), (4, "D5", 3), (8, "C5", 2), (10, "G4", 1), (11, "A4", 1),
             (12, "B4", 3.5)]
    for rep in (1, 3):
        for b, n, d in motif:
            ev.append(((rep * 16 + b) * beat, d * beat, midi(n), "kalimba", 0.38))
    return render(ev, 64 * beat, {"pad": 0.8, "bell": 0.7, "kalimba": 0.6, "bass": 0.1}, 3.5,
                  delay={"time": beat * 0.75, "feedback": 0.45, "insts": {"bell"}})


def track_ch5_osc():
    """Bob Wobbles: a swaying 3/4 waltz, oom-pah-pah plucks under a kalimba that swings
    up and back like a pendulum. 108 bpm, G major."""
    bpm = 108
    beat = 60.0 / bpm
    prog = [chord("G2 B2 D3"), chord("E2 G2 B2"), chord("C3 E3 G3"), chord("D3 F#3 A3")]
    ev = []
    bars = 24
    for bar in range(bars):
        ch = prog[(bar // 2) % 4]
        b0 = bar * 3
        ev.append((b0 * beat, 1.6 * beat, ch[0] - 12, "bass", 0.55))
        for k in (1, 2):
            for m in ch[1:]:
                ev.append(((b0 + k) * beat, 0.5 * beat, m + 12, "pluck", 0.16))
        if bar % 4 == 0:
            for m in ch:
                ev.append((b0 * beat, 12 * beat - 0.2, m + 12, "pad", 0.32))
    # A swing: up three steps, hang at the top, back down. Twice, the second wider.
    swing = [(0, "D5", 1), (1, "G5", 1), (2, "B5", 2), (4, "A5", 1), (5, "F#5", 1), (6, "D5", 2),
             (9, "E5", 1), (10, "G5", 1), (11, "C6", 2), (13, "B5", 1), (14, "G5", 1), (15, "E5", 2),
             (18, "D5", 1), (19, "F#5", 1), (20, "A5", 2), (22, "G5", 1), (23, "E5", 1), (24, "F#5", 1),
             (25, "D5", 1), (26, "B4", 1), (27, "C5", 1), (28, "D5", 3)]
    for rep in range(2):
        off = rep * 36
        for b, n, d in swing:
            m = midi(n) + (12 if rep == 1 and b in (2, 11, 20) else 0)
            ev.append(((off + b) * beat, d * beat, m, "kalimba", 0.36))
    for b in range(bars * 3):
        if b % 3 == 0:
            ev.append(((b + 1.5) * beat, 0.1, 0, "shaker", 0.12))
    return render(ev, bars * 3 * beat, {"pad": 0.6, "kalimba": 0.55, "pluck": 0.35, "bass": 0.1, "shaker": 0.2}, 2.6,
                  delay={"time": beat * 1.5, "feedback": 0.3, "insts": {"kalimba"}})


def track_ch6_waves():
    """Making Waves: rolling and tidal. Arpeggios run up and back like pulses on a rope,
    two kalimba voices answer each other from both ends. 92 bpm, E minor in 6/8 feel."""
    bpm = 92
    beat = 60.0 / bpm
    prog = [chord("E2 B2 G3"), chord("C3 G3 E4"), chord("G2 D3 B3"), chord("D3 A3 F#4")]
    ev = []
    bars = 16
    for bar in range(bars):
        ch = prog[bar % 4]
        b0 = bar * 4
        ev.append((b0 * beat, 3.8 * beat, ch[0] - 12, "bass", 0.5))
        for m in ch:
            ev.append((b0 * beat, 4 * beat - 0.1, m + 12, "pad", 0.3))
        # A pulse travelling along: up the chord and back, in triplets.
        tones = [ch[0], ch[1], ch[2], ch[0] + 12, ch[2], ch[1]]
        for k, m in enumerate(tones * 2):
            ev.append(((b0 + k * (2 / 3)) * beat, 0.6 * beat, m + 24, "bell", 0.1 + 0.04 * (k % 6 == 3)))
    call = [(0, "B4", 1.5), (1.5, "E5", 1.5), (3, "G5", 2)]
    answer = [(0, "F#5", 1.5), (1.5, "D5", 1.5), (3, "B4", 2)]
    for rep in range(4):
        off = rep * 16
        for b, n, d in call:
            ev.append(((off + b) * beat, d * beat, midi(n), "kalimba", 0.34))
        for b, n, d in answer:
            ev.append(((off + 8 + b) * beat, d * beat, midi(n) - (12 if rep % 2 else 0), "kalimba", 0.3))
    return render(ev, bars * 4 * beat, {"pad": 0.8, "bell": 0.6, "kalimba": 0.6, "bass": 0.1}, 3.0,
                  delay={"time": beat * (2 / 3), "feedback": 0.4, "insts": {"bell", "kalimba"}})


def track_ch7_light():
    """Bob Sees the Light: glassy and spacious. A slow sine pad in D lydian (the raised
    fourth sounds like light), bells that climb like rays and a kalimba that answers
    from higher up. 76 bpm, 4/4, no drums: waiting and aiming should feel calm."""
    bpm = 76
    beat = 60.0 / bpm
    prog = [chord("D3 A3 F#4"), chord("E3 B3 G#4"), chord("B2 F#3 D4"), chord("G2 D3 B3")]
    ev = []
    bars = 12
    for bar in range(bars):
        ch = prog[bar % 4]
        b0 = bar * 4
        ev.append((b0 * beat, 3.9 * beat, ch[0] - 12, "bass", 0.35))
        for m in ch:
            ev.append((b0 * beat, 4 * beat - 0.05, m + 12, "pad", 0.3))
        # A ray: the chord climbs in eighths, two octaves up, then holds.
        tones = [ch[0], ch[1], ch[2], ch[0] + 12, ch[1] + 12, ch[2] + 12]
        for k, m in enumerate(tones):
            ev.append(((b0 + k * 0.5) * beat, 0.8 * beat, m + 12, "bell", 0.07 + 0.015 * k))
    melody = [(0, "A5", 2), (2, "G#5", 1), (3, "F#5", 1), (4, "E5", 3), (8, "B5", 2), (10, "A5", 1),
              (11, "F#5", 1), (12, "D5", 4)]
    for rep in range(3):
        off = rep * 16
        for b, n, d in melody:
            ev.append(((off + b) * beat, d * beat, midi(n) + (12 if rep == 1 else 0), "kalimba", 0.3))
    return render(ev, bars * 4 * beat, {"pad": 0.9, "bell": 0.7, "kalimba": 0.6, "bass": 0.1}, 3.4,
                  delay={"time": beat * 0.75, "feedback": 0.45, "insts": {"bell", "kalimba"}})


def track_ch8_momentum():
    """Bob Isn't Alone: a lazy jazz trio for Bob and Rob. Walking bass, a swung ride,
    a soft brush on two and four, comping chords on the offbeats and a vibraphone
    line that bumps into itself (notes hand over to the next voice, like momentum).
    ii-V-I-VI in F, 96 bpm, swung eighths."""
    bpm = 96
    beat = 60.0 / bpm
    swing = 0.62  # the second eighth comes late: swung
    prog = [("G2", chord("F3 A#3 D4")), ("C3", chord("E3 A#3 D4")), ("F2", chord("E3 A3 C4")), ("D3", chord("F#3 C4 E4")),
            ("G2", chord("F3 A#3 D4")), ("C3", chord("E3 A#3 D4")), ("F2", chord("E3 A3 C4")), ("F2", chord("E3 A3 D4"))]
    # Walking bass: root, a step, the fifth-ish, a lead-in a half step from the next root.
    walks = [[0, 2, 3, 5], [0, 4, 7, 6], [0, 2, 4, 7], [0, 3, 6, 8],
             [0, 2, 3, 5], [0, 4, 7, 6], [0, 4, 7, 9], [0, 7, 4, 1]]
    ev = []
    bars = 16
    for bar in range(bars):
        root_name, ch = prog[bar % 8]
        root = midi(root_name)
        b0 = bar * 4
        for k, step in enumerate(walks[bar % 8]):
            ev.append(((b0 + k) * beat, 0.9 * beat, root + step, "bass", 0.55 - 0.05 * (k % 2)))
        for k in range(4):
            ev.append(((b0 + k) * beat, 0.1, 0, "hat", 0.22))
            ev.append(((b0 + k + swing) * beat, 0.1, 0, "hat", 0.12 if k % 2 else 0.16))
        for k in (1, 3):
            ev.append(((b0 + k) * beat, 0.2, 0, "brush", 0.28))
        # Comping: a short chord on the and-of-two, sometimes on the and-of-four.
        hits = [1 + swing] + ([3 + swing] if bar % 2 else [])
        for h in hits:
            for m in ch:
                ev.append(((b0 + h) * beat, 0.35 * beat, m + 12, "pluck", 0.09))
    melody = [(0, "D5", 1), (1, "F5", 0.62), (1.62, "A5", 1.38), (4, "G5", 1), (5, "E5", 1), (6, "C5", 2),
              (8, "C5", 1), (9, "E5", 0.62), (9.62, "A5", 2.38), (12, "F#5", 1), (13, "A5", 1), (14, "C6", 2),
              (16, "A#5", 1), (17, "A5", 1), (18, "G5", 2), (20, "E5", 1), (21, "G5", 1), (22, "A#5", 2),
              (24, "A5", 2), (26, "G5", 1), (27, "E5", 1), (28, "F5", 4)]
    for rep in range(2):
        off = rep * 32
        for b, n, d in melody:
            ev.append(((off + b) * beat, d * beat, midi(n) - (12 if rep else 0), "vibes", 0.28))
    return render(ev, bars * 4 * beat, {"vibes": 0.5, "pluck": 0.4, "bass": 0.08, "brush": 0.3}, 2.2,
                  delay={"time": beat * 0.75, "feedback": 0.25, "insts": {"vibes"}})


def track_ch9_thermo():
    """Bob Gets Hot: a low drone that warms up. A held D pad that swells over the loop
    and settles again (cold, warm, cold), a slow bass pulse like a heartbeat,
    shaker ticks that get busier as it warms (more jiggle), and a kalimba that only
    comes out when it is warm. 84 bpm, D dorian. The loop is seamless."""
    bpm = 84
    beat = 60.0 / bpm
    bars = 12
    prog = [chord("D3 A3 F4"), chord("D3 A3 E4"), chord("C3 G3 E4"), chord("D3 A3 F4")]
    ev = []
    for bar in range(bars):
        ch = prog[bar % 4]
        b0 = bar * 4
        warm = 0.5 - 0.5 * np.cos(2 * np.pi * bar / bars)  # 0 cold .. 1 warm .. back
        ev.append((b0 * beat, 3.9 * beat, ch[0] - 12, "bass", 0.45))
        ev.append(((b0 + 2) * beat, 1.5 * beat, ch[0] - 12, "bass", 0.3))
        for m in ch:
            ev.append((b0 * beat, 4 * beat - 0.05, m + 12, "pad", 0.25 + 0.1 * warm))
        n_shake = 2 + int(round(warm * 6))
        for k in range(n_shake * 2):
            ev.append(((b0 + k * 4 / (n_shake * 2)) * beat, 0.1, 0, "shaker", 0.1 + 0.15 * warm))
        if warm > 0.4:
            for k, m in enumerate([ch[2] + 12, ch[1] + 12, ch[2] + 14, ch[0] + 24]):
                ev.append(((b0 + k) * beat, 0.9 * beat, m, "kalimba", 0.12 + 0.2 * warm))
    return render(ev, bars * 4 * beat, {"pad": 0.9, "kalimba": 0.6, "bass": 0.1, "shaker": 0.2}, 3.0,
                  delay={"time": beat * 0.5, "feedback": 0.35, "insts": {"kalimba"}})


def track_ch_charge():
    """Opposites Attract: a crackly little electro loop. A plucked arpeggio that
    jumps between a high and a low voice every note (plus, minus, plus, minus),
    a bell that pings when they meet in the middle, a ticking hat like static
    and a bass that only plays roots. 112 bpm, E minor."""
    bpm = 112
    beat = 60.0 / bpm
    bars = 16
    prog = [chord("E3 G3 B3"), chord("C3 E3 G3"), chord("D3 F#3 A3"), chord("B2 D#3 F#3")]
    ev = []
    for bar in range(bars):
        ch = prog[(bar // 2) % 4]
        b0 = bar * 4
        ev.append((b0 * beat, 1.8 * beat, ch[0] - 12, "bass", 0.5))
        ev.append(((b0 + 2.5) * beat, 1.2 * beat, ch[0] - 12, "bass", 0.35))
        for k in range(8):
            hi = k % 2 == 0
            m = ch[k // 2 % 3] + (24 if hi else 12)
            ev.append(((b0 + k * 0.5) * beat, 0.4 * beat, m, "pluck", 0.16 if hi else 0.12))
            ev.append(((b0 + k * 0.5) * beat, 0.05, 0, "hat", 0.08 + (0.06 if k % 4 == 2 else 0.0)))
        if bar % 2 == 1:
            ev.append(((b0 + 3) * beat, 1.0 * beat, ch[1] + 24, "bell", 0.18))
        for m in ch:
            ev.append((b0 * beat, 4 * beat - 0.05, m + 12, "pad", 0.12))
    return render(ev, bars * 4 * beat, {"pluck": 0.5, "bell": 0.6, "pad": 0.9, "bass": 0.1}, 2.4,
                  delay={"time": beat * 0.75, "feedback": 0.3, "insts": {"pluck", "bell"}})


def track_ch_magnet():
    """Round and Round: an arpeggio that goes round a circle of six notes and never
    stops, over a slow pad; every fourth bar the circle turns the other way (flip
    the field, flip the turn). A soft brush keeps time. 100 bpm, A dorian."""
    bpm = 100
    beat = 60.0 / bpm
    bars = 16
    prog = [chord("A2 E3 C4"), chord("G2 D3 B3"), chord("F2 C3 A3"), chord("G2 D3 B3")]
    ev = []
    for bar in range(bars):
        ch = prog[bar % 4]
        b0 = bar * 4
        circle = [ch[0] + 24, ch[1] + 12, ch[2] + 12, ch[0] + 24 + 7, ch[2] + 12 + 2, ch[1] + 24]
        if bar % 8 >= 4:
            circle = circle[::-1]
        for k in range(12):
            ev.append(((b0 + k / 3.0) * beat, 0.5 * beat, circle[(bar * 12 + k) % 6], "vibes", 0.16))
        ev.append((b0 * beat, 3.9 * beat, ch[0] - 12, "bass", 0.45))
        for m in ch:
            ev.append((b0 * beat, 4 * beat - 0.05, m + 12, "pad", 0.18))
        for k in (1, 3):
            ev.append(((b0 + k) * beat, 0.2, 0, "brush", 0.18))
    return render(ev, bars * 4 * beat, {"vibes": 0.5, "pad": 0.9, "bass": 0.1, "brush": 0.3}, 2.6,
                  delay={"time": beat * 2.0 / 3.0, "feedback": 0.35, "insts": {"vibes"}})


def track_ch_nuclear():
    """Falling Apart: a calm, slightly eerie loop. A low pad, a heartbeat bass, and
    Geiger-like ticks whose pattern is fixed but sounds random; a bell motif that
    halves every two bars (8 notes, 4, 2, 1), then starts again. 90 bpm, D minor."""
    bpm = 90
    beat = 60.0 / bpm
    bars = 16
    prog = [chord("D3 F3 A3"), chord("A#2 D3 F3"), chord("C3 E3 G3"), chord("A2 C#3 E3")]
    rng = np.random.default_rng(7)
    ticks = sorted(rng.uniform(0, 4, size=9))
    motif = [midi(n) for n in ["D5", "F5", "A5", "C6", "A5", "F5", "E5", "D5"]]
    ev = []
    for bar in range(bars):
        ch = prog[(bar // 2) % 4]
        b0 = bar * 4
        ev.append((b0 * beat, 0.6 * beat, ch[0] - 12, "bass", 0.45))
        ev.append(((b0 + 0.5) * beat, 0.6 * beat, ch[0] - 12, "bass", 0.3))
        for m in ch:
            ev.append((b0 * beat, 4 * beat - 0.05, m + 12, "pad", 0.2))
        for k, x in enumerate(ticks):
            ev.append(((b0 + x) * beat, 0.03, 0, "hat", 0.06 + 0.05 * (k % 3 == 0)))
        if bar % 2 == 0:
            n = 8 >> ((bar // 2) % 4)
            for k in range(n):
                ev.append(((b0 + k * 8.0 / 8) * beat, 0.8 * beat, motif[k], "bell", 0.16))
    return render(ev, bars * 4 * beat, {"bell": 0.7, "pad": 0.9, "bass": 0.1}, 3.0,
                  delay={"time": beat * 0.75, "feedback": 0.4, "insts": {"bell"}})


def track_ch_rotation():
    """Bob Gets a Size: a slow waltz that turns. Bass on one, plucked chords on two and
    three, a vibes tune that circles up and back down, and a brush that swirls. 3/4,
    96 bpm, G major / E minor. The loop is seamless."""
    bpm = 96
    beat = 60.0 / bpm
    bars = 16
    prog = [chord("G3 B3 D4"), chord("E3 G3 B3"), chord("C3 E3 G3"), chord("D3 F#3 A3")]
    tune = [midi(n) for n in ["D5", "G5", "B5", "G5", "E5", "G5", "C5", "E5", "G5", "F#5", "A5", "D5"]]
    ev = []
    for bar in range(bars):
        ch = prog[bar % 4]
        b0 = bar * 3
        ev.append((b0 * beat, 1.8 * beat, ch[0] - 12, "bass", 0.45))
        for k in (1, 2):
            for m in ch:
                ev.append(((b0 + k) * beat, 0.8 * beat, m, "pluck", 0.14))
        ev.append(((b0 + 1.5) * beat, 0.05, 0, "brush", 0.07))
        ev.append(((b0 + 2.5) * beat, 0.05, 0, "brush", 0.07))
        if bar % 8 >= 2:
            for k in range(3):
                ev.append(((b0 + k) * beat, 0.9 * beat, tune[(bar % 4) * 3 + k], "vibes", 0.16))
    return render(ev, bars * 3 * beat, {"vibes": 0.6, "pluck": 0.7, "bass": 0.1, "brush": 0.3}, 2.2,
                  delay={"time": beat * 0.75, "feedback": 0.3, "insts": {"vibes"}})


def track_ch_deep():
    """Another Direction: a lydian walk that opens up. Each bar a kalimba figure
    steps through the chord in two octaves; every second bar it climbs into a
    third, as if the music found the extra direction too. Deep pad, slow bass,
    a soft step on every beat (Bob has feet now). 84 bpm, E lydian."""
    bpm = 84
    beat = 60.0 / bpm
    bars = 16
    prog = [chord("E3 G#3 B3"), chord("F#3 A#3 C#4"), chord("C#3 E3 G#3"), chord("B2 D#3 F#3")]
    ev = []
    for bar in range(bars):
        ch = prog[(bar // 2) % 4]
        b0 = bar * 4
        ev.append((b0 * beat, 3.8 * beat, ch[0] - 12, "bass", 0.42))
        for m in ch:
            ev.append((b0 * beat, 4 * beat - 0.05, m + 12, "pad", 0.16))
        octaves = (12, 24, 36) if bar % 2 == 1 else (12, 24)
        figure = [ch[k] + o for o in octaves for k in range(3)]
        step = 4.0 / len(figure)
        for k, m in enumerate(figure):
            ev.append(((b0 + k * step) * beat, 0.6 * beat, m, "kalimba", 0.2 if k % 3 == 0 else 0.14))
        for k in range(4):
            ev.append(((b0 + k) * beat, 0.05, 0, "brush", 0.08 + 0.05 * (k % 2 == 0)))
    return render(ev, bars * 4 * beat, {"kalimba": 0.6, "pad": 0.9, "bass": 0.1, "brush": 0.25}, 3.0,
                  delay={"time": beat * 0.75, "feedback": 0.35, "insts": {"kalimba"}})


def track_ch_smash():
    """Smash!: a bubbly, driving loop. Staccato plucks bubble up in pairs that
    split apart (one note climbs, its twin falls), a punchy bass on the beat
    and a clap on two and four; every fourth bar a bell rings out where two
    lines meet. 118 bpm, C minor."""
    bpm = 118
    beat = 60.0 / bpm
    bars = 16
    prog = [chord("C3 D#3 G3"), chord("G#2 C3 D#3"), chord("D#3 G3 A#3"), chord("G2 B2 D3")]
    ev = []
    for bar in range(bars):
        ch = prog[bar % 4]
        b0 = bar * 4
        for k in range(4):
            ev.append(((b0 + k) * beat, 0.45 * beat, ch[0] - 12, "bass", 0.42))
        for k in (1, 3):
            ev.append(((b0 + k) * beat, 0.1, 0, "clap", 0.18))
        for k in range(8):
            up = ch[k % 3] + 24 + k
            down = ch[k % 3] + 24 - k
            ev.append(((b0 + k * 0.5) * beat, 0.2 * beat, up, "pluck", 0.14))
            if k % 2 == 1:
                ev.append(((b0 + k * 0.5) * beat, 0.2 * beat, down, "pluck", 0.1))
        if bar % 4 == 3:
            ev.append(((b0 + 3) * beat, 1.5 * beat, ch[2] + 24, "bell", 0.2))
        for m in ch:
            ev.append((b0 * beat, 4 * beat - 0.05, m + 12, "pad", 0.1))
    return render(ev, bars * 4 * beat, {"pluck": 0.4, "bell": 0.6, "pad": 0.8, "bass": 0.1, "clap": 0.2}, 1.8,
                  delay={"time": beat * 0.5, "feedback": 0.25, "insts": {"pluck", "bell"}})


def track_ch_speed():
    """Speed Limit: a fast, light-footed loop that keeps almost catching up.
    Arpeggios run upwards in ever shorter steps and stop just under the top
    note (light speed), a steady bass, and a slow pad that ticks like a
    second clock at half speed. 132 bpm, D major."""
    bpm = 132
    beat = 60.0 / bpm
    bars = 16
    prog = [chord("D3 F#3 A3"), chord("B2 D3 F#3"), chord("G2 B2 D3"), chord("A2 C#3 E3")]
    ev = []
    for bar in range(bars):
        ch = prog[bar % 4]
        b0 = bar * 4
        for k in (0, 2):
            ev.append(((b0 + k) * beat, 0.9 * beat, ch[0] - 12, "bass", 0.4))
        # Steps that halve: the run creeps up and never reaches the top.
        pos = 0.0
        step = 1.0
        for k in range(7):
            ev.append(((b0 + pos) * beat, 0.25 * beat, ch[k % 3] + 24 + 12 * (k // 3), "pluck", 0.13))
            pos += step
            step = max(0.25, step * 0.6)
        if bar % 2 == 1:
            ev.append(((b0 + 3.5) * beat, 0.4 * beat, ch[2] + 36, "bell", 0.12))
        for m in ch:
            ev.append((b0 * beat, 4 * beat - 0.05, m + 12, "pad", 0.09))
        ev.append(((b0 + 1) * beat, 0.05, 0, "brush", 0.1))
        ev.append(((b0 + 3) * beat, 0.05, 0, "brush", 0.1))
    return render(ev, bars * 4 * beat, {"pluck": 0.4, "bell": 0.6, "pad": 0.8, "bass": 0.1, "brush": 0.25}, 1.6,
                  delay={"time": beat * 0.75, "feedback": 0.3, "insts": {"pluck", "bell"}})


TRACKS = {
    "ch1_line": track_ch1_line,
    "ch2_up": track_ch2_up,
    "ch3_energy": track_ch3_energy,
    "ch4_fields": track_ch4_fields,
    "ch5_osc": track_ch5_osc,
    "ch6_waves": track_ch6_waves,
    "ch7_light": track_ch7_light,
    "ch8_momentum": track_ch8_momentum,
    "ch9_thermo": track_ch9_thermo,
    "ch_charge": track_ch_charge,
    "ch_magnet": track_ch_magnet,
    "ch_deep": track_ch_deep,
    "ch_nuclear": track_ch_nuclear,
    "ch_smash": track_ch_smash,
    "ch_rotation": track_ch_rotation,
    "ch_speed": track_ch_speed,
}


def write_ogg(samples: np.ndarray, path: Path) -> None:
    pcm = (np.clip(samples, -1.0, 1.0) * 32767).astype("<i2")
    with tempfile.TemporaryDirectory() as tmp:
        wav_path = Path(tmp) / "t.wav"
        with wave.open(str(wav_path), "wb") as w:
            w.setnchannels(1)
            w.setsampwidth(2)
            w.setframerate(RATE)
            w.writeframes(pcm.tobytes())
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", str(wav_path),
                        "-c:a", "libvorbis", "-q:a", "0", "-map_metadata", "-1",
                        "-fflags", "+bitexact", "-flags:a", "+bitexact", str(path)], check=True)


def main(argv: list[str]) -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    for name in argv or list(TRACKS):
        samples = TRACKS[name]()
        path = OUT / f"{name}.ogg"
        write_ogg(samples, path)
        print(f"{path.name}: {len(samples) / RATE:.1f} s, {path.stat().st_size / 1024:.0f} KB")


if __name__ == "__main__":
    main(sys.argv[1:])
