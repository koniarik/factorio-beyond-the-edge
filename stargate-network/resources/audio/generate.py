#!/usr/bin/env python3
"""Generate the Stargate sound bank and encode it as Ogg Vorbis.

Every sound but the voice is synthesised from seeded noise and oscillators, and the voice comes from
Piper with its random variation off, so a rerun over unchanged code writes identical files. Needs
ffmpeg with libvorbis, and Piper with its John voice for the voice (see PIPER_SETUP). Helpers are
duplicated from warp-drive's generator on purpose: the mods share no code. Six of the seven stargate-*
sounds, kept from Stargate 0.1, are mixed from the patterns measured in the film's gate sounds (see the
elements below), mainly its kawoosh and wash, with Warp Drive's hall, swell, drone, wind and thump;
they are due to be replaced. The dial, DHD, and voice sounds below them are designed from scratch.

  stargate-open     the kawoosh, designed from scratch: water hammer on the ring, a jet roaring out,
                    a pulsing cavity and bubbles, a slurp back, then the puddle and the hum
  stargate-close    the veil collapsing: the wash backwards, the hum bending down, a thump, a dead stop
  stargate-depart   stepping in: a small falling kawoosh
  stargate-arrive   stepping out: a swell up to a small rising kawoosh ARRIVE_PEAK seconds in,
                    matching the 64-tick arrival (scripts/transfer.lua)
  stargate-car-in   a carriage plunging in: a fast falling kawoosh and a passing roar
  stargate-car-out  a carriage breaking out: a rising kawoosh and a roar rushing away
  stargate-hum      the open gate's seamless loop: a gigawatt drone and the gap's wind

Stargate Network's dial (scripts/gate.lua and scripts/dhd.lua), designed from scratch:

  dial-spin-short   the inner ring turning to the next glyph, for a DHD chevron (0.75 s): a heavy
                    ratchet, steel teeth knocking past a pawl
  dial-spin-long    the same for a dialing-computer chevron (2.5 s)
  dial-chevron      a chevron encoding: a heavy thud, then a dull clank as it seats
  dial-lock         chevron seven locking: a heavier thud and clank, and a surge of power
  dial-fail         chevron seven will not lock: the clunk starts, the ring slips and winds down
  dial-rumble-short-N  the rising rumble from chevron four to the lock, for a DHD dial, in three
                       parts of one chevron each (N 1 to 3), so a cancelled dial falls quiet
  dial-rumble-long-N   the same for a dialing-computer dial
  dial-incoming     the receiving gate's alarm: three pulses of a two-tone buzzer
  dhd-key           a DHD glyph key: a glassy click
  dhd-dome          the DHD's centre dome: a deep, glassy press
  voice-*           the call-outs, spoken by Piper's John voice through an intercom filter
"""

from __future__ import annotations

import argparse
import math
import random
import shutil
import struct
import subprocess
import tempfile
import wave
from collections.abc import Callable, Sequence
from pathlib import Path

SAMPLE_RATE = 48_000
VORBIS_QUALITY = 5
PEAK = 0.8

OUTPUT_DIRECTORY = Path(__file__).resolve().parent


def clamp(value: float, minimum: float = 0.0, maximum: float = 1.0) -> float:
    return max(minimum, min(maximum, value))


def smoothstep(value: float) -> float:
    value = clamp(value)
    return value * value * (3.0 - 2.0 * value)


def samples_for(seconds: float) -> int:
    return round(seconds * SAMPLE_RATE)


def noise(count: int, seed: int) -> list[float]:
    generator = random.Random(seed)
    return [generator.uniform(-1.0, 1.0) for _ in range(count)]


def svf(samples: Sequence[float], cutoff: float | Sequence[float], q: float = 0.707, mode: str = "low") -> list[float]:
    """State-variable filter; `cutoff` may vary per sample. Band output has unity peak gain."""
    k = 1.0 / q
    varying = not isinstance(cutoff, (int, float))

    def coefficients(frequency: float) -> tuple[float, float, float]:
        g = math.tan(math.pi * clamp(frequency, 10.0, 0.45 * SAMPLE_RATE) / SAMPLE_RATE)
        a1 = 1.0 / (1.0 + g * (g + k))
        return a1, g * a1, g * g * a1

    a1, a2, a3 = coefficients(cutoff[0] if varying else cutoff)
    ic1 = ic2 = 0.0
    output: list[float] = []
    for index, x in enumerate(samples):
        if varying:
            a1, a2, a3 = coefficients(cutoff[index])
        v3 = x - ic2
        v1 = a1 * ic1 + a2 * v3
        v2 = ic2 + a2 * ic1 + a3 * v3
        ic1 = 2.0 * v1 - ic1
        ic2 = 2.0 * v2 - ic2
        output.append(v2 if mode == "low" else k * v1 if mode == "band" else x - k * v1 - v2)
    return output


def normalize(samples: Sequence[float], peak: float = PEAK) -> list[float]:
    measured = max(abs(sample) for sample in samples) or 1.0
    return [sample * peak / measured for sample in samples]


def fade_edges(samples: list[float], fade_in: float = 0.004, fade_out: float = 0.08) -> list[float]:
    count = len(samples)
    rise, fall = samples_for(fade_in), samples_for(fade_out)
    return [s * smoothstep(i / rise) * smoothstep((count - 1 - i) / fall) for i, s in enumerate(samples)]


# Elements: the separate patterns heard in the film's gate sounds, each rendered alone so they can be judged
# and then mixed into every sound the same way. Measured from the film's open and close (3.4 s each):
#   rumble   a sub-bass roar centred near 68 Hz under the whole sound, pulsing irregularly 2-4 times a second
#   chord    a harmonic stack on a ~163 Hz fundamental (partials near 650-2000 Hz), with close detuned pairs
#            that beat; it glides up about a fifth in its first 0.2 s, holds, and stops dead (open, 0.1-1.0 s)
#   kawoosh  a band of noise sweeping down from ~4 kHz to ~500 Hz and straight back up: the splash (open, 1.0-1.6 s)
#   wash     broadband noise up to ~5 kHz that wobbles and decays slowly: the veil settling (open, 1.6-3.4 s)
#   ripple   a low tone wandering between 150 and 250 Hz: the puddle's surface (open, 1.8-2.6 s)
#   whine    a thin steady tone near 1.2 kHz with slight vibrato (close, throughout, clearest at 2.1-2.7 s)
#   thump    a low swell at 100-150 Hz, the veil falling in on itself (close, 1.75 s)
#   cut      not a sound but an envelope: the close stops dead at 2.8 s, leaving only a faint room tail
ELEMENT_DURATION = 3.0


def element_rumble(count: int = samples_for(ELEMENT_DURATION), seed: int = 0xE001) -> list[float]:
    generator = random.Random(seed)
    low = svf(svf(noise(count, seed), 90), 90)
    pulses = [(generator.uniform(1.4, 4.2), generator.uniform(0, math.tau)) for _ in range(3)]
    output = []
    for index in range(count):
        time = index / SAMPLE_RATE
        pulse = 0.55 + 0.45 * sum(math.sin(math.tau * rate * time + phase) for rate, phase in pulses) / len(pulses)
        tone = math.sin(math.tau * 68 * time + 0.6 * math.sin(math.tau * 0.7 * time))
        output.append(pulse * (3.0 * low[index] + 0.25 * tone))
    return normalize(output)


def element_chord(count: int = samples_for(ELEMENT_DURATION), seed: int = 0xE002, glide: float = 0.2) -> list[float]:
    generator = random.Random(seed)
    partials = []
    for harmonic in range(4, 13):
        for detune in (0.0, generator.uniform(2.0, 6.0)):
            partials.append((harmonic, detune, generator.uniform(0, math.tau), generator.uniform(0.4, 1.0) / harmonic ** 0.5))
    phases = [phase for _, _, phase, _ in partials]
    output = []
    for index in range(count):
        time = index / SAMPLE_RATE
        fundamental = 163 * (2 / 3 + (1 / 3) * smoothstep(time / glide))
        value = 0.0
        for number, (harmonic, detune, _, gain) in enumerate(partials):
            phases[number] += math.tau * (fundamental * harmonic + detune) / SAMPLE_RATE
            value += gain * math.sin(phases[number])
        output.append(value)
    return normalize(output)


def element_kawoosh(count: int = samples_for(ELEMENT_DURATION), seed: int = 0xE003, down: float = 0.25, up: float = 0.3) -> list[float]:
    def cutoff(time: float) -> float:
        if time < down:
            return 4000 * (500 / 4000) ** smoothstep(time / down)
        return 500 * (4000 / 500) ** smoothstep((time - down) / up)

    band = svf(noise(count, seed), [cutoff(i / SAMPLE_RATE) for i in range(count)], q=2.5, mode="band")
    body = svf(noise(count, seed + 1), 700)
    output = []
    for index in range(count):
        time = index / SAMPLE_RATE
        envelope = smoothstep(time / 0.03) * (1.0 if time < down + up else math.exp(-(time - down - up) / 0.25))
        output.append(envelope * (band[index] + 0.6 * body[index] * math.exp(-time / 0.35)))
    return normalize(output)


def element_wash(count: int = samples_for(ELEMENT_DURATION), seed: int = 0xE004, decay: float = 1.4) -> list[float]:
    generator = random.Random(seed)
    wobbles = [(generator.uniform(3.0, 9.0), generator.uniform(0, math.tau)) for _ in range(2)]
    cutoffs = [2500 + 1500 * math.sin(math.tau * 0.8 * i / SAMPLE_RATE) for i in range(count)]
    hiss = svf(svf(noise(count, seed), cutoffs), 250, mode="high")
    output = []
    for index in range(count):
        time = index / SAMPLE_RATE
        wobble = 0.7 + 0.3 * sum(math.sin(math.tau * rate * time + phase) for rate, phase in wobbles) / 2
        output.append(hiss[index] * wobble * smoothstep(time / 0.08) * math.exp(-time / decay))
    return normalize(output)


def element_ripple(count: int = samples_for(ELEMENT_DURATION), seed: int = 0xE005) -> list[float]:
    generator = random.Random(seed)
    drifts = [(generator.uniform(0.6, 2.5), generator.uniform(0, math.tau)) for _ in range(3)]
    phase = 0.0
    output = []
    for index in range(count):
        time = index / SAMPLE_RATE
        frequency = 200 + 50 * sum(math.sin(math.tau * rate * time + offset) for rate, offset in drifts) / 3
        phase += math.tau * frequency / SAMPLE_RATE
        output.append((math.sin(phase) + 0.3 * math.sin(2 * phase)) * smoothstep(time / 0.2))
    return normalize(output)


def element_whine(count: int = samples_for(ELEMENT_DURATION)) -> list[float]:
    phase = 0.0
    output = []
    for index in range(count):
        time = index / SAMPLE_RATE
        phase += math.tau * (1210 + 12 * math.sin(math.tau * 5.5 * time)) / SAMPLE_RATE
        output.append(math.sin(phase) * smoothstep(time / 0.3))
    return normalize(output)


def element_thump(count: int = samples_for(ELEMENT_DURATION), at: float = 0.2) -> list[float]:
    phase = 0.0
    output = []
    for index in range(count):
        elapsed = index / SAMPLE_RATE - at
        frequency = 150 - 50 * smoothstep(elapsed / 0.3)
        phase += math.tau * frequency / SAMPLE_RATE
        envelope = 0.0 if elapsed < -0.08 else smoothstep((elapsed + 0.08) / 0.08) * math.exp(-max(0.0, elapsed) / 0.18)
        output.append(envelope * math.sin(phase))
    return normalize(output)


def elements() -> dict[str, Callable[[], Sequence[float]]]:
    return {
        "rumble": element_rumble,
        "chord": element_chord,
        "kawoosh": element_kawoosh,
        "wash": element_wash,
        "ripple": element_ripple,
        "whine": element_whine,
        "thump": element_thump,
    }


# Building blocks borrowed from Warp Drive's generator (mono here; the mods share no code), so the
# gate and the drive sound like the same family of machines.


def silence(seconds: float) -> list[float]:
    return [0.0] * samples_for(seconds)


def place(target: list[float], source: Sequence[float], at: float, gain: float = 1.0) -> None:
    offset = samples_for(at)
    for index, sample in enumerate(source):
        if 0 <= offset + index < len(target):
            target[offset + index] += gain * sample


def film_splash(seconds: float, seed: int, top: float = 4000, bottom: float = 500, down: float = 0.25,
                up: float = 0.3, ring: float = 0.25, body: float = 0.6) -> list[float]:
    """The film's splash: a noise band sweeping from `top` down to `bottom` and back up, over a dull
    burst. `up = 0` sweeps down only (plunging in); `down = 0` sweeps up only (breaking out)."""
    count = samples_for(seconds)

    def cutoff(time: float) -> float:
        if time < down:
            return top * (bottom / top) ** smoothstep(time / down)
        return bottom * (top / bottom) ** smoothstep((time - down) / up) if up else bottom

    band = svf(noise(count, seed), [cutoff(i / SAMPLE_RATE) for i in range(count)], q=2.5, mode="band")
    dull = svf(noise(count, seed + 1), 700)
    output = []
    for index in range(count):
        time = index / SAMPLE_RATE
        shape = smoothstep(time / 0.02) * (1.0 if time < down + up else math.exp(-(time - down - up) / ring))
        output.append(shape * (band[index] + body * dull[index] * math.exp(-time / 0.35)))
    return output


def wash(seconds: float, seed: int, decay: float = 1.4, attack: float = 0.08) -> list[float]:
    """The film's settling veil: broad hiss whose brightness and loudness wobble as it fades."""
    count = samples_for(seconds)
    generator = random.Random(seed)
    wobbles = [(generator.uniform(3.0, 9.0), generator.uniform(0, math.tau)) for _ in range(2)]
    cutoffs = [2500 + 1500 * math.sin(math.tau * 0.8 * i / SAMPLE_RATE) for i in range(count)]
    hiss = svf(svf(noise(count, seed), cutoffs), 250, mode="high")
    output = []
    for index in range(count):
        time = index / SAMPLE_RATE
        wobble = 0.7 + 0.3 * sum(math.sin(math.tau * rate * time + phase) for rate, phase in wobbles) / 2
        output.append(hiss[index] * wobble * smoothstep(time / attack) * math.exp(-time / decay))
    return output


def sub_drop(seconds: float, start: float, end: float, sweep: float, decay: float) -> list[float]:
    """A saturated falling sine: the chest-thump under every impact."""
    phase = 0.0
    output = []
    for index in range(samples_for(seconds)):
        time = index / SAMPLE_RATE
        phase += math.tau * (end + (start - end) * math.exp(-time / sweep)) / SAMPLE_RATE
        output.append(smoothstep(time / 0.003) * math.exp(-time / decay) * math.tanh(2.2 * math.sin(phase)))
    return output


def puff(seconds: float, decay: float, cutoff: float, seed: int) -> list[float]:
    """A soft, low burst of displaced air."""
    raw = [x * smoothstep(i / samples_for(0.008)) * math.exp(-(i / SAMPLE_RATE) / decay)
           for i, x in enumerate(noise(samples_for(seconds), seed))]
    return svf(raw, cutoff)


def jet_flange(seconds: float, low_ms: float, high_ms: float, sweep: float, decay: float, seed: int) -> list[float]:
    """Noise through a feedback comb whose delay sweeps: the phasing roar of something passing fast."""
    count = samples_for(seconds)
    source = noise(count, seed)
    comb = [0.0] * count
    for index in range(count):
        time = index / SAMPLE_RATE
        position = index - (low_ms + (high_ms - low_ms) * (1.0 - math.exp(-time / sweep))) * SAMPLE_RATE / 1000.0
        before = math.floor(position)
        delayed = 0.0
        if before >= 0:
            after = comb[before + 1] if before + 1 < index else comb[before]
            delayed = comb[before] + (after - comb[before]) * (position - before)
        comb[index] = source[index] + 0.75 * delayed
    return [0.25 * x * smoothstep(i / samples_for(0.03)) * math.exp(-(i / SAMPLE_RATE) / decay)
            for i, x in enumerate(svf(comb, 5000.0))]


def wind_howl(seconds: float, centres: Sequence[float], seed: int, attack: float = 0.08, decay: float = 1e9) -> list[float]:
    """Resonant bands of noise wandering slowly in pitch: wind howling through the gap between worlds."""
    count = samples_for(seconds)
    generator = random.Random(seed)
    source = noise(count, seed)
    howl = [0.0] * count
    for centre in centres:
        rate, phase = generator.uniform(0.15, 0.4), generator.uniform(0, math.tau)
        path = [centre * (1.0 + 0.18 * math.sin(math.tau * rate * i / SAMPLE_RATE + phase)) for i in range(count)]
        for index, sample in enumerate(svf(source, path, q=9.0, mode="band")):
            howl[index] += sample
    return [0.9 * x * smoothstep(i / samples_for(attack)) * math.exp(-(i / SAMPLE_RATE) / decay) for i, x in enumerate(howl)]


HUM_FUNDAMENTAL = 50.0
HUM_THROB = 1.5


def hum_bloom(seconds: float, attack: float, decay: float = 1e9, fall: float = 0.0) -> list[float]:
    """The powered gate's drone: harmonics of HUM_FUNDAMENTAL beating against slightly sharp twins,
    breathing at HUM_THROB. `fall` bends the pitch down by that fraction over the sound (powering off)."""
    phases = [0.0] * 20
    output = []
    count = samples_for(seconds)
    for index in range(count):
        time = index / SAMPLE_RATE
        bend = 1.0 - fall * smoothstep(index / count)
        value = 0.0
        for twin, detune in enumerate((0.0, 0.35)):
            partial = 0.0
            for harmonic in range(1, 11):
                slot = twin * 10 + harmonic - 1
                # Rounded to quarter hertz so every partial completes whole cycles in the hum loop.
                frequency = round(4 * (harmonic * HUM_FUNDAMENTAL + detune * harmonic ** 0.5)) / 4
                phases[slot] += math.tau * bend * frequency / SAMPLE_RATE
                partial += math.sin(phases[slot]) / harmonic ** 0.85
            value += math.tanh(0.7 * partial)
        throb = 0.75 + 0.25 * math.cos(math.tau * HUM_THROB * time)
        output.append(0.5 * value * throb * smoothstep(time / attack) * math.exp(-time / decay))
    return output


# Freeverb tunings at 44.1 kHz, scaled to the output rate.
COMB_TUNING = (1116, 1188, 1277, 1356, 1422, 1491, 1557, 1617)
ALLPASS_TUNING = (556, 441, 341, 225)


def hall(source: Sequence[float], tail: float = 1.0, room: float = 0.86, damp: float = 0.3) -> list[float]:
    """Freeverb-style hall (one channel of Warp Drive's): the big room the gate's sounds ring in."""
    scale = SAMPLE_RATE / 44_100
    padded = list(source) + silence(tail)
    mixed = [0.0] * len(padded)
    for tuning in COMB_TUNING:
        buffer = [0.0] * round(tuning * scale)
        position = 0
        store = 0.0
        for index, x in enumerate(padded):
            output = buffer[position]
            store = output * (1.0 - damp) + store * damp
            buffer[position] = 0.015 * x + store * room
            mixed[index] += output
            position = (position + 1) % len(buffer)
    for tuning in ALLPASS_TUNING:
        buffer = [0.0] * round(tuning * scale)
        position = 0
        for index, x in enumerate(mixed):
            delayed = buffer[position]
            buffer[position] = x + 0.5 * delayed
            mixed[index] = delayed - x
            position = (position + 1) % len(buffer)
    return mixed


def reverse_swell(source: Sequence[float], seconds: float) -> list[float]:
    """The reversed hall of a hit: a crescendo that sucks into the moment it lands."""
    return hall(source)[:samples_for(seconds)][::-1]


def master(samples: Sequence[float], seconds: float, peak: float = PEAK, drive: float = 1.6) -> list[float]:
    """Cut to length, soft-saturate so impacts are dense rather than peaky, and level."""
    cut = list(samples[:samples_for(seconds)]) + silence(max(0.0, seconds - len(samples) / SAMPLE_RATE))
    return fade_edges(normalize([math.tanh(drive * x) for x in normalize(cut, 1.0)], peak))


# The sound bank kept from Stargate 0.1: built from the film's splash and wash, ringing in the same
# hall, over the gate's hum, so they read as one machine. The opening sound (generate_open, the
# kawoosh) is no longer among them; it is designed from scratch further down.

CLOSE_HIT = 1.1
CLOSE_DURATION = 2.4
DEPART_DURATION = 1.6
ARRIVE_PEAK = 64 / 60
ARRIVE_DURATION = ARRIVE_PEAK + 1.1
CAR_DURATION = 0.9
# The hum loops while a gate is open; every component completes whole cycles in it, so it repeats
# without a seam. 4 s holds 200 cycles of 50 Hz and 6 of the 1.5 Hz throb.
HUM_DURATION = 4.0


def generate_close() -> list[float]:
    """The veil collapsing: the wash played backwards sucks into the ring while the hum bends down
    and the wind falls away, then a thump and a dead stop at CLOSE_HIT, leaving only the hall."""
    output = silence(CLOSE_DURATION + 1.0)
    place(output, wash(CLOSE_HIT, 0x0C01, decay=0.5)[::-1], 0.0, 0.9)
    place(output, [x * (1 - smoothstep(i / samples_for(CLOSE_HIT))) for i, x in
                   enumerate(hum_bloom(CLOSE_HIT, attack=0.01, fall=0.45))], 0.0, 0.2)
    place(output, wind_howl(CLOSE_HIT, (410.0, 270.0, 180.0), 0x0C02, attack=0.02, decay=0.5), 0.0, 0.175)
    hit = film_splash(1.0, 0x0C03, top=2200, bottom=250, down=0.12, up=0.0, ring=0.08, body=0.9)
    place(output, hit, CLOSE_HIT, 0.8)
    place(output, sub_drop(1.2, 110.0, 35.0, sweep=0.12, decay=0.35), CLOSE_HIT, 0.9)
    place(output, puff(0.8, 0.1, 1100.0, 0x0C04), CLOSE_HIT, 0.9)
    pre = silence(CLOSE_HIT)
    place(pre, wash(CLOSE_HIT, 0x0C01, decay=0.5)[::-1], 0.0, 0.5)
    place(output, hall(pre + hit, tail=0.0), 0.0, 0.7)
    return master(output, CLOSE_DURATION)


def generate_depart() -> list[float]:
    """Stepping into the veil: a small kawoosh sweeping down, a breath of wash, the hall."""
    splash = film_splash(1.2, 0x0D01, top=3500, bottom=400, down=0.18, up=0.2, ring=0.2, body=0.4)
    output = silence(DEPART_DURATION + 1.0)
    place(output, splash, 0.0, 1.0)
    place(output, puff(0.6, 0.08, 1200.0, 0x0D02), 0.0, 0.6)
    place(output, wash(DEPART_DURATION - 0.2, 0x0D03, decay=0.45), 0.2, 0.5)
    place(output, hall(splash, tail=0.0), 0.0, 0.7)
    return master(output, DEPART_DURATION)


def generate_arrive() -> list[float]:
    """Stepping out: a reversed hall swells up to ARRIVE_PEAK, matching the 64-tick arrival in
    scripts/transfer.lua, where a small rising kawoosh breaks out with a thump."""
    splash = film_splash(1.2, 0x0A01, top=3500, bottom=400, down=0.0, up=0.22, ring=0.25, body=0.5)
    output = silence(ARRIVE_DURATION + 1.0)
    place(output, reverse_swell(splash, ARRIVE_PEAK), 0.0, 1.0)
    place(output, splash, ARRIVE_PEAK - 0.05, 0.9)
    place(output, sub_drop(0.8, 90.0, 40.0, sweep=0.15, decay=0.3), ARRIVE_PEAK, 0.45)
    place(output, puff(0.6, 0.1, 1200.0, 0x0A02), ARRIVE_PEAK, 0.7)
    place(output, wash(ARRIVE_DURATION - ARRIVE_PEAK, 0x0A03, decay=0.5), ARRIVE_PEAK + 0.1, 0.45)
    place(output, hall(splash, tail=0.0), ARRIVE_PEAK - 0.05, 0.6)
    return master(output, ARRIVE_DURATION)


def generate_car_in() -> list[float]:
    """One carriage plunging into the veil: a fast falling kawoosh, a puff, and the phasing roar
    of the carriage rushing past."""
    output = silence(CAR_DURATION + 1.0)
    splash = film_splash(CAR_DURATION, 0xCA01, top=4000, bottom=350, down=0.16, up=0.0, ring=0.18, body=0.7)
    place(output, splash, 0.0, 1.0)
    place(output, jet_flange(CAR_DURATION, 0.4, 6.0, sweep=0.2, decay=0.22, seed=0xCA02), 0.0, 1.4)
    place(output, sub_drop(0.6, 80.0, 40.0, sweep=0.1, decay=0.15), 0.0, 0.35)
    place(output, puff(0.5, 0.07, 1000.0, 0xCA03), 0.0, 0.7)
    place(output, hall(splash, tail=0.0), 0.0, 0.5)
    return master(output, CAR_DURATION, peak=PEAK * 0.8)


def generate_car_out() -> list[float]:
    """One carriage breaking out of the veil: a rising kawoosh and the roar of it rushing away."""
    output = silence(CAR_DURATION + 1.0)
    splash = film_splash(CAR_DURATION, 0xCB01, top=4000, bottom=350, down=0.0, up=0.16, ring=0.18, body=0.7)
    place(output, splash, 0.0, 1.0)
    place(output, jet_flange(CAR_DURATION, 6.0, 0.4, sweep=0.2, decay=0.25, seed=0xCB02), 0.0, 1.4)
    place(output, puff(0.5, 0.07, 1000.0, 0xCB03), 0.05, 0.6)
    place(output, hall(splash, tail=0.0), 0.0, 0.5)
    return master(output, CAR_DURATION, peak=PEAK * 0.8)


def generate_hum() -> list[float]:
    """The open gate's loop: a gigawatt drone, the dimensional gap's wind howling through it, and a
    faint wash of the veil. Noise is filtered over two passes and the second kept, so the loop's end
    flows into its start; the howl's pitch wander completes whole cycles in the loop."""
    count = samples_for(HUM_DURATION)
    source = noise(count, 0x4D01)
    howl = [0.0] * count
    for centre, cycles, phase in ((180.0, 1, 0.0), (270.0, 1, 2.1), (410.0, 2, 4.0), (620.0, 1, 1.0)):
        path = [centre * (1.0 + 0.15 * math.sin(math.tau * cycles * i / count + phase)) for i in range(count)]
        for index, sample in enumerate(svf(source + source, path + path, q=9.0, mode="band")[count:]):
            howl[index] += sample
    hiss = svf(svf(source + source, 2200), 300, mode="high")[count:]
    rumble = svf(svf(source + source, 90), 90)[count:]
    drone = hum_bloom(HUM_DURATION, attack=1e-6)
    output = []
    for index in range(count):
        breathe = 0.6 + 0.4 * math.sin(math.tau * 3 * index / count)
        output.append(0.55 * drone[index] + 0.7 * howl[index] * breathe + 0.12 * hiss[index] + 1.5 * rumble[index])
    return normalize(output, PEAK * 0.35)


# Stargate Network's dial. Every part is designed from scratch out of the helpers above: the ring's
# grind, the chevron's two-part clunk (a thud as it drops, a clank as it seats), the lock, the slip,
# the rumble, the alarm, the DHD's crystal keys, and the voice.

def partials(seconds: float, frequencies: Sequence[float], decay: float, detune: float = 0.0) -> list[float]:
    """Struck metal or crystal: inharmonic sine partials, each decaying faster the higher it is."""
    output = []
    for index in range(samples_for(seconds)):
        time = index / SAMPLE_RATE
        value = 0.0
        for number, frequency in enumerate(frequencies):
            rate = decay / (1.0 + 0.35 * number)
            value += math.sin(math.tau * frequency * (1.0 + detune * number) * time) * math.exp(-time / rate) / (1 + number)
        output.append(smoothstep(time / 0.0015) * value)
    return output


# The in-plane bending modes of a free steel ring, f_n proportional to n(n^2-1)/sqrt(n^2+1), for
# n = 5 to 11. The constant 7.7 Hz is that of a ring 6 m across and 0.3 m deep (c*h/sqrt(12)/R^2/tau
# with c = 5000 m/s). They come out at 181, 266, 366, 481, 612, 759 and 920 Hz: dense, fixed, and
# not harmonics of anything, which is what makes struck or rubbed steel sound like steel.
RING_MODES = tuple(7.7 * n * (n * n - 1) / math.sqrt(n * n + 1) for n in range(5, 12))


def spin_speed(count: int, rise: float, fall: float) -> list[float]:
    """The ring's speed, 0 to 1: it eases up over the first `rise` of the spin and eases down over
    the last `fall` (both fractions of its length). Every layer follows it, so a spin starts and
    ends in silence."""
    return [smoothstep(i / count / rise) * smoothstep((1.0 - i / count) / fall) for i in range(count)]


def full_speed_level(layer: list[float], speed: list[float]) -> float:
    """A layer's RMS at full speed (its mean square weighted by speed squared), so the short and the
    long spin are mixed and levelled alike whatever share of each is ramp."""
    return math.sqrt(sum(x * x for x in layer) / sum(v * v for v in speed)) or 1.0


def blend(speed: list[float], *layers: tuple[float, list[float]]) -> list[float]:
    """Sum (gain, layer) pairs, each layer first brought to the same full-speed level."""
    output = [0.0] * len(speed)
    for gain, layer in layers:
        scale = gain / full_speed_level(layer, speed)
        for index, value in enumerate(layer):
            output[index] += scale * value
    return output


def resonate(excitation: list[float], modes, q: float, tilt: float = 0.8) -> list[float]:
    """Ring the fixed `modes` with an excitation; higher modes are weaker by (f0/f)^tilt."""
    output = [0.0] * len(excitation)
    for frequency in modes:
        gain = (modes[0] / frequency) ** tilt
        for index, value in enumerate(svf(excitation, frequency, q=q, mode="band")):
            output[index] += gain * value
    return output


def finish(output: list[float], speed: list[float], top: float = 1500.0, limit: float = 3.0) -> list[float]:
    """Drop what lies below 40 Hz, roll off above `top` at 36 dB an octave to keep the voice band
    clear, round peaks above `limit` times the full-speed level, and level to PEAK * 0.5."""
    output = svf(svf(svf(svf(output, 40.0, mode="high"), top), top), top)
    ceiling = limit * full_speed_level(output, speed)
    return normalize(fade_edges([ceiling * math.tanh(x / ceiling) for x in output], 0.03, 0.03), PEAK * 0.5)




def spin(seconds: float, seed: int) -> list[float]:
    """The inner ring turning, as a heavy ratchet: the ring's teeth dropping past a pawl, up to 22 a second. Each tooth is a
    dull knock of struck steel (the ring's lower modes, about 40 ms long) on a short thud, so the
    clatter comes slowly, runs together into a growl at speed, and separates again as the ring
    stops. Nothing in a knock lies above 1 kHz: it is a clack, not a chink. (Chosen by ear from six
    metallic candidates, after three noise grinds sounded wrong.)"""
    count = samples_for(seconds)
    speed = spin_speed(count, 0.3, 0.42)
    generator = random.Random(seed)
    knocks = [0.0] * count
    tones = ((RING_MODES[0], RING_MODES[2], RING_MODES[4]), (RING_MODES[1], RING_MODES[3], RING_MODES[5]))
    strikes = [partials(0.22, tone, 0.045, detune=0.002) for tone in tones]
    phase, passed, due = 0.5, 0, 1.0
    for index, v in enumerate(speed):
        phase += 22.0 * v / SAMPLE_RATE
        if phase >= due:  # each tooth falls up to 6 % of a pitch early or late
            passed += 1
            due = passed + 1 + generator.uniform(-0.06, 0.06)
            gain = (0.35 + 0.65 * v) * generator.uniform(0.7, 1.0)
            place(knocks, strikes[passed % 2], index / SAMPLE_RATE, gain)
            place(knocks, puff(0.09, 0.014, 240.0, seed + 16 + passed), index / SAMPLE_RATE, 5.0 * gain)
    tail = samples_for(0.05)
    knocks = [x * smoothstep((count - 1 - i) / tail) for i, x in enumerate(knocks)]
    weight = [x * v for x, v in zip(svf(svf(noise(count, seed + 2), 120.0), 120.0), speed)]
    drag = resonate([x * v for x, v in zip(svf(noise(count, seed + 3), 900.0), speed)], RING_MODES, q=30.0)
    return finish(blend(speed, (1.0, knocks), (0.4, weight), (0.3, drag)), speed, top=1300.0, limit=3.5)



def clunk(heavy: bool, seed: int) -> list[float]:
    """A chevron dropping and seating: a thud, then a dull clank of heavy metal. `heavy` is chevron
    seven's: lower, longer, and louder."""
    output = silence(1.2 if heavy else 0.7)
    seat = 0.22 if heavy else 0.16
    place(output, sub_drop(0.6 if heavy else 0.4, 120.0 if heavy else 140.0, 40.0 if heavy else 60.0,
                           sweep=0.03, decay=0.18 if heavy else 0.09), 0.0, 1.0)
    place(output, puff(0.3, 0.05 if heavy else 0.04, 900.0, seed), 0.0, 0.8)
    # Low, dark partials only: a bright metal ring read as a "chink" under the voice.
    clank = (130.0, 350.0, 640.0, 1050.0) if heavy else (180.0, 470.0, 820.0, 1300.0)
    place(output, partials(1.0 if heavy else 0.5, clank, 0.25 if heavy else 0.08, detune=0.003), seat, 0.45)
    place(output, sub_drop(0.3, 100.0, 55.0, sweep=0.03, decay=0.07), seat, 0.5)
    place(output, hall(output, tail=0.0, room=0.7), 0.0, 0.25)
    return output


# The kawoosh (stargate-open), designed from scratch.

# The opening burst. The vortex leaves the ring OPEN_BURST seconds in, is fully out a third of a
# second later, churns, and has fallen back into the ring by 1.5 s.
OPEN_DURATION = 3.4
OPEN_BURST = 0.1


def curve(seconds: float, points) -> list[float]:
    """An envelope through (time, value) points, eased between them and held flat outside them."""
    output = []
    segment = 0
    for index in range(samples_for(seconds)):
        time = index / SAMPLE_RATE
        while segment + 2 < len(points) and time >= points[segment + 1][0]:
            segment += 1
        (t0, v0), (t1, v1) = points[segment], points[segment + 1]
        output.append(v0 + (v1 - v0) * smoothstep((time - t0) / (t1 - t0)))
    return output


def loud(samples, window: float = 0.05) -> list[float]:
    """Scale a layer so its loudest 50 ms has an RMS of 1. Layers then mix by how loud they are at
    their loudest, whatever their sample peaks."""
    size = samples_for(window)
    best = max(sum(x * x for x in samples[start:start + size]) for start in range(0, len(samples), size))
    scale = math.sqrt(size / best) if best else 1.0
    return [x * scale for x in samples]


def flutter(count: int, seed: int, rate: float, depth: float) -> list[float]:
    """Turbulence: a gain that wanders around 1 by up to `depth`, about `rate` times a second, so a
    roar churns and surges instead of hissing evenly."""
    slow = svf(svf(noise(count, seed), rate), rate)
    scale = depth / (max(abs(x) for x in slow) or 1.0)
    return [1.0 + scale * x for x in slow]


def bubbles(seconds: float, seed: int, density, low: float, high: float, lift: float = 0.12) -> list[float]:
    """Air bubbles in liquid, the cue that makes a roar read as water. Each is a Minnaert ping: a
    sine at 3.26 / radius Hz (1 cm rings at 326 Hz) that dies in a few tens of cycles and chirps
    upward as the bubble nears the surface. Damping follows van den Doel's fit, 0.043 f + 0.0014
    f^1.5 a second, and big bubbles are louder. `density` is bubbles a second, per sample; pitches
    are spread evenly in octaves from `low` to `high`."""
    generator = random.Random(seed)
    output = silence(seconds)
    ceiling = max(density) or 1.0
    time = 0.0
    while True:
        time += generator.expovariate(ceiling)
        if time >= seconds:
            return output
        if generator.random() * ceiling > density[min(len(density) - 1, samples_for(time))]:
            continue
        frequency = low * (high / low) ** generator.random()
        damping = 0.043 * frequency + 0.0014 * frequency ** 1.5
        gain = generator.uniform(0.4, 1.0) * (low / frequency) ** 0.75
        rise = lift * damping * generator.uniform(0.5, 2.0)
        offset = samples_for(time)
        phase = 0.0
        for index in range(min(samples_for(5.0 / damping), len(output) - offset)):
            t = index / SAMPLE_RATE
            phase += math.tau * frequency * (1.0 + rise * t) / SAMPLE_RATE
            output[offset + index] += gain * smoothstep(t / 0.0008) * math.exp(-damping * t) * math.sin(phase)


def slurp(seconds: float, seed: int, floor: float, ceiling: float, q: float = 2.5) -> list[float]:
    """Liquid sucked back into a closing cavity. A collapsing cavity's radius falls as
    (1 - t/T)^0.4 (Rayleigh), so its pitch, proportional to 1/radius, climbs slowly and then
    races; the noise of the inrush rides that pitch from `floor`, swells, and stops as it shuts."""
    count = samples_for(seconds)
    path = [min(ceiling, floor * max(1e-4, 1.0 - i / count) ** -0.4) for i in range(count)]
    high = svf(noise(count, seed), path, q=q, mode="band")
    body = svf(noise(count, seed + 1), [0.5 * f for f in path], q=q, mode="band")
    stop = samples_for(0.012)
    return [(x + 0.8 * y) * (i / count) ** 1.6 * smoothstep((count - 1 - i) / stop)
            for i, (x, y) in enumerate(zip(high, body))]


def puddle(seconds: float, seed: int, drone: float = 0.15, lap: float = 0.07, drips: float = 0.05) -> list[float]:
    """What is left once the vortex has fallen back: the calm surface lapping (a low band of noise
    breathing at twice the hum's throb), a few last bubbles, and the hum's own drone blooming
    underneath, so the hum loop has something to continue from."""
    count = samples_for(seconds)
    surface = svf(svf(noise(count, seed), 520.0), 150.0, mode="high")
    lapping = loud([x * (0.65 + 0.35 * math.sin(math.tau * 2.0 * HUM_THROB * i / SAMPLE_RATE)) for i, x in enumerate(surface)])
    last = loud(bubbles(seconds, seed + 1, curve(seconds, ((0.0, 0.0), (0.15, 26.0), (1.2, 5.0), (seconds, 1.0))), 380.0, 1500.0))
    bloom = loud(hum_bloom(seconds, attack=1.1))
    output = []
    for index in range(count):
        time = index / SAMPLE_RATE
        calm = math.exp(-time / 1.3)
        output.append(smoothstep((time - 0.03) / 0.45) * (lap * (0.35 + 0.65 * calm) * lapping[index]
                                                          + drips * calm * last[index]) + drone * bloom[index])
    return output


def clear_voice(samples, start: float = 0.38, end: float = 1.36, cutoff: float = 950.0) -> list[float]:
    """Darken the sound while the call-out speaks. "Chevron seven locked" (voice-locked-7) runs from
    0.33 to 1.44 s, over the churn and the collapse, so once the burst is out (`start`) everything
    above `cutoff` rolls off at 24 dB an octave, and opens again as the voice ends (`end`). The
    burst itself and the moment of collapse stay bright."""
    path = []
    for index in range(len(samples)):
        time = index / SAMPLE_RATE
        closed = smoothstep((time - start) / 0.16) * (1.0 - smoothstep((time - end) / 0.14))
        path.append(6000.0 * (cutoff / 6000.0) ** closed)
    return svf(svf(samples, path), path)


def jet(seconds: float, seed: int, speed, low: float = 200.0, span: float = 1000.0) -> list[float]:
    """A liquid jet tearing through air. Its turbulence is a broad band of noise whose pitch and
    loudness follow the jet's `speed` (0 to 1, per sample): faster flow sheds smaller, louder
    eddies. A second band an octave and a half lower is the body of the flow."""
    count = samples_for(seconds)
    churn = flutter(count, seed, 13.0, 0.55)
    roar = svf(svf(noise(count, seed + 1), [low + span * v for v in speed], q=0.8, mode="band"), 2600.0)
    body = svf(noise(count, seed + 2), [0.55 * low + 0.33 * span * v for v in speed], q=1.1, mode="band")
    return [(r + 1.3 * b) * v ** 1.5 * c for r, b, v, c in zip(roar, body, speed, churn)]


def cavity(seconds: float, seed: int, beats, sizes, base: float = 58.0) -> list[float]:
    """A gas cavity pulsing in liquid, as an underwater blast's bubble does: it swells, collapses,
    and rebounds, smaller and quicker each time. `beats` are the moments it is smallest and `sizes`
    its greatest radius in each swing between them. Its tone runs at `base` / radius Hz, so every
    swing dips and climbs ("wub"), and the swings rise in pitch as they shrink. The tone carries
    its second and third harmonics, so it is heard on small speakers, and the noise of the liquid
    moving around it follows at 3.5 times its pitch."""
    count = samples_for(seconds)
    radius = [0.0] * count
    for swing, size in enumerate(sizes):
        first, last = samples_for(beats[swing]), samples_for(beats[swing + 1])
        for index in range(first, min(last, count)):
            x = (index - first) / (last - first)
            radius[index] = size * (4.0 * x * (1.0 - x)) ** 0.4
    pitch = [base / max(r, 0.22) for r in radius]
    rush = svf(noise(count, seed), [3.5 * f for f in pitch], q=1.5, mode="band")
    churn = flutter(count, seed + 1, 16.0, 0.5)
    phase = 0.0
    output = []
    for index in range(count):
        phase += math.tau * pitch[index] / SAMPLE_RATE
        tone = math.tanh(1.5 * (math.sin(phase) + 0.6 * math.sin(2.0 * phase) + 0.4 * math.sin(3.0 * phase)))
        output.append(radius[index] * (tone + 2.2 * rush[index] * churn[index]))
    return output




def generate_open() -> list[float]:
    """The kawoosh: the vortex bursting out of the ring as a connection locks, like a flood gate. The surge hits the steel ring like water hammer (the
    ring's own modes ring dully) with a thump, and a jet roars out through it, making the ring
    sing; a cavity pulses three times in the churn among bubbles; then the liquid is sucked back
    with a climbing slurp, the ring knocks as it shuts, and the puddle settles. Designed from physical
    effects (water hammer, a jet, a pulsing cavity, bubbles), not from the film's sounds; picked by ear
    from six candidates."""
    seconds, shut = OPEN_DURATION, 1.5
    speed = curve(seconds, ((0.0, 0.0), (OPEN_BURST - 0.02, 0.14), (0.24, 1.0), (0.45, 0.6), (0.8, 0.42),
                            (1.1, 0.36), (shut - 0.1, 0.0)))
    flow = jet(seconds, 0x0F01, speed, low=180.0, span=900.0)
    ringing = resonate(flow, RING_MODES, q=14.0)
    beats, sizes = (OPEN_BURST + 0.12, 0.66, 0.98, 1.2), (0.9, 0.7, 0.55)
    hammer = (RING_MODES[0], RING_MODES[2], RING_MODES[4], RING_MODES[6])
    gurgle = bubbles(seconds, 0x0F05, curve(seconds, ((0.15, 0.0), (0.4, 150.0), (1.0, 110.0), (shut, 40.0), (1.8, 0.0))),
                     170.0, 900.0)
    output = silence(seconds)
    place(output, loud(flow), 0.0, 0.85)
    place(output, loud(ringing), 0.0, 0.5)
    place(output, sub_drop(1.3, 110.0, 34.0, sweep=0.15, decay=0.5), OPEN_BURST, 0.85)
    place(output, loud(puff(0.6, 0.09, 1400.0, 0x0F07)), OPEN_BURST, 0.7)
    place(output, loud(partials(1.2, hammer, 0.3, detune=0.002)), OPEN_BURST, 0.55)
    place(output, loud(cavity(seconds, 0x0F03, beats, sizes, base=66.0)), 0.0, 0.4)
    for number, beat in enumerate(beats[1:-1]):
        place(output, sub_drop(0.45, 95.0, 40.0, sweep=0.04, decay=0.13), beat, 0.36)
        place(output, loud(puff(0.25, 0.04, 520.0 + 120.0 * number, 0x0F10 + number)), beat, 0.3)
    place(output, loud(gurgle), 0.0, 0.32)
    place(output, loud(slurp(0.42, 0x0F06, 240.0, 1400.0)), shut - 0.42, 0.7)
    place(output, sub_drop(0.8, 90.0, 36.0, sweep=0.06, decay=0.28), shut, 0.75)
    place(output, loud(puff(0.4, 0.05, 650.0, 0x0F08)), shut, 0.45)
    place(output, loud(partials(0.8, hammer[:3], 0.18, detune=0.002)), shut, 0.22)
    place(output, loud(hall(output, tail=0.0, room=0.8)), 0.0, 0.16)
    place(output, puddle(seconds - shut, 0x0F09), shut, 1.0)
    return master(clear_voice(output), seconds)


def generate_dial_spin_short() -> list[float]:
    return spin(0.6, 0x5601)


def generate_dial_spin_long() -> list[float]:
    return spin(2.2, 0x5601)


def generate_dial_chevron() -> list[float]:
    return master(clunk(False, 0x5201), 0.7)


def generate_dial_lock() -> list[float]:
    """Chevron seven's heavy clunk, then power surging into the ring (a rising band of noise)."""
    output = clunk(True, 0x5301) + silence(0.6)
    count = samples_for(0.9)
    surge = svf(noise(count, 0x5302), [400.0 * 4.5 ** smoothstep(i / count) for i in range(count)], q=3.0, mode="band")
    place(output, [x * smoothstep(i / samples_for(0.1)) * math.exp(-(i / SAMPLE_RATE) / 0.4) for i, x in enumerate(surge)], 0.18, 0.5)
    return master(output, 1.6)


def generate_dial_fail() -> list[float]:
    """The clunk starts, then the ring slips: its grind slows and falls, the power whines down, and it
    stops with a dull thud. No ratchet click: it would tick under "Chevron seven will not lock"."""
    seconds = 1.8
    output = silence(seconds)
    start = clunk(False, 0x5401)[:samples_for(0.15)]
    fade = samples_for(0.008)
    place(output, [x * smoothstep((len(start) - 1 - i) / fade) for i, x in enumerate(start)], 0.0, 1.0)
    count = samples_for(1.25)
    grind = svf(noise(count, 0x5402), [900.0 * (300.0 / 900.0) ** (i / count) for i in range(count)], q=1.4, mode="band")
    texture = svf(svf(noise(count, 0x5404), 12.0), 12.0)
    scale = max(abs(x) for x in texture) or 1.0
    slip = []
    for index in range(count):
        progress = index / count
        whine = math.sin(math.tau * (220.0 - 110.0 * progress) * index / SAMPLE_RATE)
        rough = 0.6 + 0.4 * texture[index] / scale
        slip.append(smoothstep(index / fade) * (1.0 - 0.6 * progress) * (0.7 * grind[index] * rough + 0.25 * whine))
    place(output, slip, 0.12, 0.9)
    place(output, sub_drop(0.5, 100.0, 45.0, sweep=0.04, decay=0.15), 1.32, 0.9)
    place(output, puff(0.3, 0.06, 700.0, 0x5403), 1.32, 0.6)
    return master(output, seconds)


def rumble(seconds: float, seed: int) -> list[float]:
    """The gate gathering power from chevron four to the lock: a low roar and a tone that both rise,
    throbbing twice a second, at full strength as the lock comes."""
    count = samples_for(seconds)
    roar = svf(noise(count, seed), [60.0 + 120.0 * smoothstep(i / count) for i in range(count)], q=0.9)
    phase, output = 0.0, []
    for index in range(count):
        time, progress = index / SAMPLE_RATE, index / count
        phase += math.tau * (38.0 + 24.0 * progress) / SAMPLE_RATE
        throb = 0.8 + 0.2 * math.sin(math.tau * 2.0 * time)
        envelope = (0.15 + 0.85 * smoothstep(progress)) * smoothstep((seconds - time) / 0.15)
        output.append(envelope * throb * (2.5 * roar[index] + 0.45 * math.tanh(1.8 * math.sin(phase))))
    return normalize(output, PEAK * 0.6)


# Each part overlaps the next by RUMBLE_OVERLAP, fading out while the next fades in, so the three play
# as one rise when nothing cancels the dial.
RUMBLE_OVERLAP = 0.1


def rumble_part(chevron: float, seed: int, part: int) -> list[float]:
    """Part `part` (1 to 3) of the rumble over three chevrons of `chevron` seconds."""
    whole = rumble(3 * chevron + RUMBLE_OVERLAP, seed)
    start, length, fade = samples_for((part - 1) * chevron), samples_for(chevron + RUMBLE_OVERLAP), samples_for(RUMBLE_OVERLAP)
    piece = whole[start:start + length]
    return [x * (smoothstep(i / fade) if part > 1 else 1.0) * smoothstep((len(piece) - 1 - i) / fade)
            for i, x in enumerate(piece)]


def generate_dial_incoming() -> list[float]:
    """Three pulses of a two-tone buzzer (a low G and the D above), softened and ringing in the hall."""
    output = silence(2.4)
    pulse_count = samples_for(0.45)
    pulse = []
    for index in range(pulse_count):
        time = index / SAMPLE_RATE
        value = math.tanh(4.0 * math.sin(math.tau * 196.0 * time)) + 0.6 * math.tanh(4.0 * math.sin(math.tau * 294.0 * time))
        pulse.append(value * smoothstep(time / 0.02) * smoothstep((0.45 - time) / 0.04))
    pulse = svf(pulse, 2500.0)
    for number in range(3):
        place(output, pulse, number * 0.7, 1.0)
    place(output, hall(output, tail=0.0, room=0.75), 0.0, 0.3)
    return master(output, 2.4, drive=1.2)


def generate_dhd_key() -> list[float]:
    """A DHD glyph key: a glassy crystal click over a small thunk."""
    output = silence(0.3)
    place(output, partials(0.3, (1850.0, 2740.0, 4100.0), 0.04), 0.0, 0.8)
    place(output, sub_drop(0.12, 260.0, 180.0, sweep=0.01, decay=0.03), 0.0, 0.5)
    place(output, puff(0.05, 0.006, 3000.0, 0x5601), 0.0, 0.6)
    return master(output, 0.3, drive=1.2)


def generate_dhd_dome() -> list[float]:
    """The centre dome: a deep, falling press with a glassy shimmer and a breath of power rising."""
    output = silence(1.0)
    place(output, sub_drop(0.8, 160.0, 110.0, sweep=0.08, decay=0.25), 0.0, 1.0)
    place(output, partials(0.9, (880.0, 1320.0, 1760.0), 0.3, detune=0.002), 0.0, 0.35)
    count = samples_for(0.7)
    surge = svf(noise(count, 0x5701), [300.0 * 4.0 ** (i / count) for i in range(count)], q=2.5, mode="band")
    place(output, [x * math.sin(math.pi * i / count) for i, x in enumerate(surge)], 0.05, 0.3)
    return master(output, 1.0, drive=1.3)


# The call-outs (locale section bte-sgn-callout), spoken by Piper's en_US John voice (MIT, trained on
# public-domain LibriVox recordings), picked by ear from five voices whose licences allow a published
# mod. Piper's random variation (noise scales) is off: with it on, every run differs; with it off, the
# voice files are reproducible like the rest.
VOICE_LINES = {
    "voice-encoded-1": "Chevron one encoded",
    "voice-encoded-2": "Chevron two encoded",
    "voice-encoded-3": "Chevron three encoded",
    "voice-encoded-4": "Chevron four encoded",
    "voice-encoded-5": "Chevron five encoded",
    "voice-encoded-6": "Chevron six encoded",
    "voice-locked-7": "Chevron seven locked",
    "voice-will-not-lock": "Chevron seven will not lock",
    "voice-incoming": "Incoming wormhole",
}
VOICE_DELAY = 0.3
VOICE_MODEL = Path(__file__).resolve().parents[3] / ".cache" / "piper-voices" / "en_US-john-medium.onnx"
VOICE_FLAGS = ["--noise-scale", "0", "--noise-w-scale", "0"]
PIPER_SETUP = """Piper and its John voice are required for the voice files:
  brew install pipx python@3.13
  pipx install --python /opt/homebrew/bin/python3.13 piper-tts
  mkdir -p .cache/piper-voices && cd .cache/piper-voices   (from the repository root; .cache/ is ignored)
  curl -LO https://huggingface.co/rhasspy/piper-voices/resolve/main/en/en_US/john/medium/en_US-john-medium.onnx
  curl -LO https://huggingface.co/rhasspy/piper-voices/resolve/main/en/en_US/john/medium/en_US-john-medium.onnx.json
(onnxruntime, which Piper needs, has no build for Python 3.15 yet.)"""


def find_piper() -> str:
    """Piper's command, from PATH or pipx's ~/.local/bin, once its John voice is downloaded."""
    piper = shutil.which("piper") or shutil.which(str(Path.home() / ".local" / "bin" / "piper"))
    if not piper or not VOICE_MODEL.is_file():
        raise SystemExit(PIPER_SETUP)
    return piper


def speak(text: str) -> list[float]:
    """One line from Piper, resampled to SAMPLE_RATE and trimmed of its silences."""
    with tempfile.TemporaryDirectory() as temporary:
        path = Path(temporary) / "line.wav"
        subprocess.run([find_piper(), "-m", str(VOICE_MODEL), *VOICE_FLAGS, "-f", str(path)], input=text.encode(),
                       check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        with wave.open(str(path), "rb") as source:
            rate, frames = source.getframerate(), source.readframes(source.getnframes())
    raw = [value / 32_768.0 for (value,) in struct.iter_unpack("<h", frames)]
    loud = [index for index, value in enumerate(raw) if abs(value) > 0.01]
    if not loud:
        raise SystemExit(f"Piper wrote silence for {text!r}")
    raw = raw[max(0, loud[0] - rate // 50):loud[-1] + rate // 20]
    output = []
    for index in range(round(len(raw) * SAMPLE_RATE / rate)):
        position = index * rate / SAMPLE_RATE
        before = min(int(position), len(raw) - 1)
        after = min(before + 1, len(raw) - 1)
        output.append(raw[before] + (raw[after] - raw[before]) * (position - before))
    return output


def voice(text: str) -> list[float]:
    """The gate's intercom: the line band-limited to 280-3600 Hz, lightly overdriven, in a small room,
    after VOICE_DELAY of silence so it starts clear of the chevron's clunk."""
    line = svf(svf(speak(text), 280.0, mode="high"), 3600.0)
    line = [math.tanh(2.0 * x) for x in normalize(line, 1.0)]
    room = hall(line, tail=0.3, room=0.6, damp=0.5)
    spoken = fade_edges(normalize([dry + 0.18 * wet for dry, wet in zip(line + silence(0.3), room)], PEAK * 0.95),
                        fade_out=0.05)
    return silence(VOICE_DELAY) + spoken


def write_wave(path: Path, samples: Sequence[float]) -> None:
    pcm = bytearray()
    for sample in samples:
        pcm.extend(struct.pack("<h", round(clamp(sample, -1.0, 1.0) * 32_767.0)))
    with wave.open(str(path), "wb") as output:
        output.setnchannels(1)
        output.setsampwidth(2)
        output.setframerate(SAMPLE_RATE)
        output.writeframes(pcm)


def encode_ogg(ffmpeg: str, wave_path: Path, output_path: Path) -> None:
    subprocess.run(
        [ffmpeg, "-y", "-hide_banner", "-loglevel", "error", "-i", str(wave_path), "-map_metadata", "-1",
         "-bitexact", "-serial_offset", "1", "-c:a", "libvorbis", "-q:a", str(VORBIS_QUALITY), str(output_path)],
        check=True,
    )


def outputs() -> dict[str, Callable[[], Sequence[float]]]:
    return {
        "stargate-open": generate_open,
        "stargate-close": generate_close,
        "stargate-depart": generate_depart,
        "stargate-arrive": generate_arrive,
        "stargate-car-in": generate_car_in,
        "stargate-car-out": generate_car_out,
        "stargate-hum": generate_hum,
        "dial-spin-short": generate_dial_spin_short,
        "dial-spin-long": generate_dial_spin_long,
        "dial-chevron": generate_dial_chevron,
        "dial-lock": generate_dial_lock,
        "dial-fail": generate_dial_fail,
        **{f"dial-rumble-{length}-{part}": (lambda chevron=chevron, seed=seed, part=part: rumble_part(chevron, seed, part))
           for length, chevron, seed in (("short", 0.75, 0x5501), ("long", 2.5, 0x5502)) for part in (1, 2, 3)},
        "dial-incoming": generate_dial_incoming,
        "dhd-key": generate_dhd_key,
        "dhd-dome": generate_dhd_dome,
        **{name: (lambda text=text: voice(text)) for name, text in VOICE_LINES.items()},
    }


# Homebrew's plain ffmpeg formula has no libvorbis; its ffmpeg-full keg does.
FFMPEG_FULL = "/opt/homebrew/opt/ffmpeg-full/bin/ffmpeg"


def has_libvorbis(ffmpeg: str) -> bool:
    encoders = subprocess.run([ffmpeg, "-hide_banner", "-encoders"], capture_output=True, text=True).stdout
    return " libvorbis " in encoders


def find_ffmpeg(requested: str) -> str:
    for candidate in (shutil.which(requested), shutil.which(FFMPEG_FULL)):
        if candidate and has_libvorbis(candidate):
            return candidate
    raise SystemExit("ffmpeg with libvorbis is required; install it with: brew install ffmpeg-full")


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--ffmpeg", default="ffmpeg", help="ffmpeg executable (default: ffmpeg from PATH)")
    parser.add_argument("--only", nargs="+", metavar="NAME", help="render only these outputs, such as stargate-open")
    parser.add_argument("--out", metavar="DIR", type=Path, default=OUTPUT_DIRECTORY,
                        help="write the sound bank here instead of beside this script, to audition it")
    parser.add_argument("--elements", metavar="DIR", type=Path,
                        help="write each element alone as DIR/<element>.wav instead of the sound bank")
    arguments = parser.parse_args()
    if arguments.elements:
        arguments.elements.mkdir(parents=True, exist_ok=True)
        for name, element in elements().items():
            write_wave(arguments.elements / f"{name}.wav", fade_edges(list(element())))
            print(f"wrote {name}.wav")
        return
    ffmpeg = find_ffmpeg(arguments.ffmpeg)
    sounds = outputs()
    names = arguments.only or list(sounds)
    unknown = sorted(set(names) - set(sounds))
    if any(name.startswith("voice-") for name in names):
        find_piper()
    if unknown:
        raise SystemExit(f"unknown outputs: {', '.join(unknown)}")
    arguments.out.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory() as temporary:
        for name in names:
            wave_path = Path(temporary) / f"{name}.wav"
            write_wave(wave_path, sounds[name]())
            output_path = arguments.out / f"{name}.ogg"
            encode_ogg(ffmpeg, wave_path, output_path)
            print(f"generated {output_path.name}")


if __name__ == "__main__":
    main()
