"""Generates assets/audio/slide-drag.wav: cloth dragged over the floor.

One complete slide, not a loop: only cloth, built from overlapping rubs that slow down with the slide. Original sound, made only with Python's standard library.

Usage: python tools/generate_slide_drag.py [gentle|soft|uniform|heavy] [output.wav]
"""

import array
import math
import random
import sys
import wave
from pathlib import Path

OUTPUT = Path(__file__).resolve().parent.parent / "assets" / "audio" / "slide-drag.wav"
DEFAULT_VARIANT = "gentle"
RATE = 44100
SEED = 11
DURATION = 1.1  # Seconds. The slide lasts 0.8 at most; the rest is the tail
ATTACK = 0.05  # A soft start: cloth has no sharp hit. A variant can set its own
PEAK = 0.8

BANDS = (280, 500, 850, 1400, 2200, 3400, 5000)  # Hz
# levels: loudness of each band. rubs: rubs per second at full speed. length: seconds of each rub.
# bed: steady friction under the rubs. body: soft, low weight at the start.
VARIANTS = {
    # One smooth, muffled glide: almost no separate rubs and few high frequencies.
    "gentle": dict(levels=(0.7, 1.0, 0.75, 0.38, 0.14, 0.04, 0.0), rubs=30, length=(0.12, 0.3), bed=1.0, body=0.0, attack=0.13),
    "soft": dict(levels=(0.25, 0.5, 0.8, 1.0, 0.8, 0.5, 0.28), rubs=260, length=(0.015, 0.06), bed=0.45, body=0.0),
    "uniform": dict(levels=(0.5, 0.85, 1.0, 0.85, 0.55, 0.3, 0.14), rubs=330, length=(0.010, 0.05), bed=0.35, body=0.35),
    "heavy": dict(levels=(0.95, 1.0, 0.8, 0.5, 0.28, 0.13, 0.05), rubs=220, length=(0.018, 0.08), bed=0.35, body=0.8),
}

COUNT = int(RATE * DURATION)


def band_noise(rng, frequency, q=0.9):
    w = 2 * math.pi * frequency / RATE
    alpha, c = math.sin(w) / (2 * q), math.cos(w)
    b, a1, a2 = alpha / (1 + alpha), -2 * c / (1 + alpha), (1 - alpha) / (1 + alpha)
    out = [0.0] * COUNT
    x1 = x2 = y1 = y2 = 0.0
    for i in range(COUNT):
        x = rng.uniform(-1, 1)
        y = b * (x - x2) - a1 * y1 - a2 * y2
        x2, x1, y2, y1 = x1, x, y1, y
        out[i] = y
    level = math.sqrt(sum(y * y for y in out) / COUNT)
    return [y / level for y in out]


def slide_speed(t):
    """1 at the start, slowing to 0 at the end."""
    return max(0.0, 1 - t / DURATION) ** 0.75


def swells(rng):
    """Slow, uneven changes in pressure, as the body shifts on the cloth."""
    points = [rng.uniform(0.6, 1.0) for _ in range(int(DURATION * 9) + 3)]
    out = []
    for i in range(COUNT):
        position = i / RATE * 9
        index = int(position)
        blend = (1 - math.cos(math.pi * (position - index))) / 2
        out.append(points[index] * (1 - blend) + points[index + 1] * blend)
    return out


def rub_gain(rng, rate, length, bed):
    """Loudness over time of one band: a steady bed plus many short, smooth rubs."""
    gain = [bed] * COUNT
    t = 0.0
    while t < DURATION:
        speed = slide_speed(t)
        # Slower cloth rubs longer and more softly.
        size = max(8, int(rng.uniform(*length) * (1.6 - 0.6 * speed) * RATE))
        level = min(rng.lognormvariate(-0.9, 0.6), 1.6)
        start = int(t * RATE)
        for i in range(min(size, COUNT - start)):
            gain[start + i] += level * math.sin(math.pi * i / size) ** 2
        t += rng.expovariate(rate * (0.3 + 0.7 * speed))
    return gain


def generate(variant):
    rng = random.Random(SEED)
    settings = VARIANTS[variant]
    mix = [0.0] * COUNT
    for order, (frequency, level) in enumerate(zip(BANDS, settings["levels"])):
        noise = band_noise(rng, frequency)
        gain = rub_gain(rng, settings["rubs"] / len(BANDS) * 1.5, settings["length"], settings["bed"])
        # High frequencies die first as the slide slows down.
        falloff = 1.0 + 0.22 * order
        for i in range(COUNT):
            mix[i] += level * noise[i] * gain[i] * slide_speed(i / RATE) ** falloff

    pressure = swells(rng)
    low = band_noise(rng, 130, 0.6)
    for i in range(COUNT):
        t = i / RATE
        attack = math.sin(math.pi / 2 * min(1, t / settings.get("attack", ATTACK))) ** 2
        body = settings["body"] * 2.2 * low[i] * math.exp(-t / 0.09)
        mix[i] = attack * (mix[i] * pressure[i] + body)

    fade = int(0.1 * RATE)
    for i in range(fade):
        mix[COUNT - 1 - i] *= i / fade
    # Gentle saturation evens out random peaks.
    loudness = math.sqrt(sum(x * x for x in mix) / COUNT)
    mix = [math.tanh(x / loudness * 0.28) for x in mix]
    peak = max(abs(x) for x in mix)
    return array.array("h", (round(x / peak * PEAK * 32767) for x in mix))


def main():
    variant = sys.argv[1] if len(sys.argv) > 1 else DEFAULT_VARIANT
    output = Path(sys.argv[2]) if len(sys.argv) > 2 else OUTPUT
    if variant not in VARIANTS:
        sys.exit(f"Unknown variant {variant}. Choose one of: {', '.join(VARIANTS)}")
    samples = generate(variant)
    output.parent.mkdir(parents=True, exist_ok=True)
    with wave.open(str(output), "wb") as file:
        file.setnchannels(1)
        file.setsampwidth(2)
        file.setframerate(RATE)
        file.writeframes(samples.tobytes())
    print(f"Wrote {output} ({variant}, {DURATION} s)")


if __name__ == "__main__":
    main()
