"""Generate original lightweight Touchline sound effects using only the stdlib."""
from __future__ import annotations

import math
import random
import wave
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1] / "assets"
RATE = 22050
RNG = random.Random(670)


def save_wav(name: str, samples: list[float]) -> None:
    path = ROOT / name
    path.parent.mkdir(parents=True, exist_ok=True)
    peak = max((abs(value) for value in samples), default=1.0) or 1.0
    gain = min(0.92 / peak, 1.0)
    with wave.open(str(path), "wb") as output:
        output.setnchannels(1)
        output.setsampwidth(2)
        output.setframerate(RATE)
        frames = bytearray()
        for value in samples:
            integer = int(max(-1.0, min(1.0, value * gain)) * 32767)
            frames.extend(int(integer).to_bytes(2, "little", signed=True))
        output.writeframes(frames)


def envelope(t: float, attack: float, decay: float) -> float:
    if t < 0:
        return 0.0
    return min(1.0, t / max(attack, 1e-4)) * math.exp(-t / max(decay, 1e-4))


def footstep(variant: int) -> list[float]:
    duration = 0.19 if variant == 0 else 0.17
    count = int(duration * RATE)
    samples = []
    phase = 0.0
    noise_state = 0.0
    for i in range(count):
        t = i / RATE
        env = envelope(t, .003, .052 if variant == 0 else .044)
        raw = RNG.uniform(-1, 1)
        noise_state = .68 * noise_state + .32 * raw
        thud = math.sin(2 * math.pi * (88 if variant == 0 else 102) * t) * math.exp(-t * 24)
        wood = math.sin(2 * math.pi * (235 if variant == 0 else 310) * t) * math.exp(-t * 19)
        click = math.sin(2 * math.pi * 1450 * t) * math.exp(-t * 78)
        sample = .34 * thud + .19 * wood + .13 * noise_state * math.exp(-t * 31) + .055 * click
        samples.append(sample * (env + .18 * math.exp(-t * 17)))
    return samples


def rain_ambience() -> list[float]:
    duration = 8.0
    count = int(duration * RATE)
    samples = []
    low = mid = 0.0
    droplets = [(RNG.uniform(.1, duration - .1), RNG.uniform(.012, .035), RNG.uniform(900, 2400)) for _ in range(32)]
    for i in range(count):
        t = i / RATE
        noise = RNG.uniform(-1, 1)
        low = .992 * low + .008 * noise
        mid = .91 * mid + .09 * noise
        hiss = .45 * noise + .42 * mid + .35 * low
        drops = 0.0
        for at, strength, freq in droplets:
            d = t - at
            if 0 <= d < .075:
                drops += strength * math.sin(2 * math.pi * freq * d) * math.exp(-d * 58)
        # Small fades make the loop seam much less noticeable.
        fade = min(1.0, t / .25, (duration - t) / .25)
        samples.append((.20 * hiss + drops) * max(0.0, fade))
    return samples


def ui_click() -> list[float]:
    duration = .085
    samples = []
    for i in range(int(duration * RATE)):
        t = i / RATE
        samples.append((.34 * math.sin(2 * math.pi * 1050 * t) +
                        .15 * math.sin(2 * math.pi * 480 * t)) * math.exp(-t * 55))
    return samples


def wood_creak() -> list[float]:
    duration = .38
    samples = []
    phase = 0.0
    noise_state = 0.0
    for i in range(int(duration * RATE)):
        t = i / RATE
        freq = 180 + 110 * math.sin(t * 9.0) + 28 * math.sin(t * 31.0)
        phase += 2 * math.pi * freq / RATE
        noise_state = .82 * noise_state + .18 * RNG.uniform(-1, 1)
        env = math.sin(math.pi * t / duration) ** 1.3
        samples.append(env * (.19 * math.sin(phase) + .055 * noise_state))
    return samples


def soft_chime() -> list[float]:
    duration = .72
    samples = []
    notes = ((784, .28, 0.0), (1175, .17, .08), (1568, .08, .16))
    for i in range(int(duration * RATE)):
        t = i / RATE
        value = 0.0
        for frequency, amplitude, start in notes:
            local = t - start
            if local >= 0:
                value += amplitude * math.sin(2 * math.pi * frequency * local) * math.exp(-local * 5.4)
                value += amplitude * .16 * math.sin(2 * math.pi * frequency * 2.01 * local) * math.exp(-local * 8)
        samples.append(value)
    return samples


if __name__ == "__main__":
    save_wav("footstep_wood_1.wav", footstep(0))
    save_wav("footstep_wood_2.wav", footstep(1))
    save_wav("rain_ambience.wav", rain_ambience())
    save_wav("ui_click.wav", ui_click())
    save_wav("wood_creak.wav", wood_creak())
    save_wav("soft_chime.wav", soft_chime())
    print("Generated six original Touchline sound assets in", ROOT)
