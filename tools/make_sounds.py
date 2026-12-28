"""Builds assets/sounds: spell effects and music are synthesised here, impacts come from Kenney (CC0).
Usage: python tools/make_sounds.py <folder with impact/ and rpg/>   (needs ffmpeg)"""
import array, math, os, random, subprocess, sys, tempfile, wave
from concurrent.futures import ThreadPoolExecutor

RATE = 22050
SRC, OUT = sys.argv[1], os.path.join(os.path.dirname(__file__), "..", "assets", "sounds")
rnd = random.Random(7)
TAU = math.tau


def noise(sec, start, end, gain=1.0, attack=0.01, curve=2.0, reso=0.0):
    """Noise through a low pass that slides from start to end Hz."""
    n, low, band, out = int(sec * RATE), 0.0, 0.0, []
    for i in range(n):
        k = i / n
        f = min(0.9, 2 * math.sin(math.pi * start * (end / start) ** k / RATE))
        high = rnd.uniform(-1, 1) - low - (1.0 - reso) * band
        band += f * high
        low += f * band
        env = min(1.0, i / (attack * RATE)) * (1 - k) ** curve
        out.append((band if reso else low) * env * gain)
    return out


def tone(sec, start, end, gain=1.0, attack=0.005, curve=2.0, partials=((1, 1.0),), wobble=0.0):
    n, phase, out = int(sec * RATE), 0.0, []
    for i in range(n):
        k = i / n
        phase += TAU * start * (end / start) ** k * (1 + wobble * math.sin(TAU * 7 * i / RATE)) / RATE
        env = min(1.0, i / (attack * RATE)) * (1 - k) ** curve
        out.append(sum(a * math.sin(phase * p) for p, a in partials) * env * gain)
    return out


def mix(*layers):
    """Layers are sample lists or (delay in seconds, samples)."""
    parts = [(int(l[0] * RATE), l[1]) if isinstance(l, tuple) else (0, l) for l in layers]
    out = [0.0] * max(d + len(s) for d, s in parts)
    for d, s in parts:
        for i, v in enumerate(s):
            out[d + i] += v
    return out


def crackle(sec, gain):
    out, level = [], 0.0
    for i in range(int(sec * RATE)):
        if rnd.random() < 0.02:
            level = rnd.uniform(0.4, 1.0)
        level *= 0.985
        out.append(rnd.uniform(-1, 1) * level * gain * (1 - i / (sec * RATE)))
    return out


BELL = ((1, 1.0), (2.76, 0.5), (5.4, 0.25), (8.9, 0.1))
VOICE = ((1, 1.0), (2, 0.5), (3, 0.35), (4, 0.15))


def music(bars, boss):
    """D minor drone with slow bells. The boss version adds drums. Wraps around so it loops cleanly."""
    beat = 60 / (96 if boss else 60)
    total = int(bars * 4 * beat * RATE)
    out = [0.0] * total
    chords = [(73.4, 110.0, 174.6), (58.3, 116.5, 174.6), (65.4, 98.0, 155.6), (55.0, 110.0, 138.6)]
    step = total // len(chords)
    for c, notes in enumerate(chords):
        length = int(step * 1.35)
        for f in notes:
            for det in (0.997, 1.004):
                for i in range(length):
                    k = i / length
                    env = math.sin(math.pi * k) ** 0.7
                    p = TAU * f * det * i / RATE
                    out[(c * step + i) % total] += (math.sin(p) + 0.35 * math.sin(2 * p) + 0.12 * math.sin(3 * p)) * env * 0.055
    line = [293.7, 349.2, 329.6, 220.0, 233.1, 293.7, 261.6, 277.2]
    for b, f in enumerate(line):
        at = int(b * total / len(line))
        for i, v in enumerate(tone(3.2, f, f, 0.075, 0.004, 3.0, BELL)):
            out[(at + i) % total] += v
    if boss:
        for b in range(bars * 8):
            hit = b % 8 in (0, 3, 4, 6)
            for i, v in enumerate(tone(0.32, 95, 42, 0.5, 0.002, 3.0) if hit else noise(0.08, 3000, 1500, 0.05)):
                out[(int(b * beat / 2 * RATE) + i) % total] += v
    return out


MADE = {
    "fire": lambda: mix(noise(0.45, 900, 250, 0.9, 0.03), tone(0.3, 170, 70, 0.3)),
    "boom": lambda: mix(noise(0.8, 1400, 90, 1.3, 0.003, 2.5), tone(0.6, 90, 35, 0.8, 0.002)),
    "zap": lambda: mix(crackle(0.4, 0.8), noise(0.15, 7000, 2500, 0.5, 0.001)),
    "star": lambda: mix(tone(0.5, 1300, 260, 0.25, 0.01, 1.0, BELL), (0.33, noise(0.6, 2500, 120, 1.0, 0.002)), (0.33, tone(0.5, 110, 40, 0.7))),
    "blink": lambda: mix(tone(0.3, 300, 1100, 0.3, 0.02, 1.2, VOICE), noise(0.3, 1200, 5000, 0.25, 0.08)),
    "ward": lambda: noise(0.9, 500, 1600, 0.6, 0.25, 1.2, 0.8),
    "rage": lambda: tone(0.8, 95, 62, 0.45, 0.05, 1.2, ((1, 1), (2, 0.8), (3, 0.7), (5, 0.4), (7, 0.3)), 0.05),
    "raise": lambda: mix(tone(1.0, 110, 165, 0.3, 0.3, 1.0, VOICE, 0.02), tone(1.0, 131, 196, 0.2, 0.3, 1.0, VOICE, 0.02)),
    "pickup": lambda: tone(0.09, 620, 830, 0.3, 0.004, 1.5),
    "level": lambda: mix(tone(1.1, 293.7, 293.7, 0.3, 0.003, 2.5, BELL), (0.1, tone(1.1, 440, 440, 0.3, 0.003, 2.5, BELL)), (0.2, tone(1.3, 587.3, 587.3, 0.3, 0.003, 2.5, BELL))),
    "win": lambda: mix(*[(0.22 * i, tone(1.9, f, f, 0.3, 0.003, 2.0, BELL)) for i, f in enumerate((293.7, 370, 440, 587.3))]),
    "lose": lambda: mix(*[(0.35 * i, tone(1.8, f, f * 0.98, 0.3, 0.01, 1.6, VOICE)) for i, f in enumerate((220, 174.6, 146.8))]),
    "music_night": lambda: music(8, False),
    "music_boss": lambda: music(12, True),
}
# name: (Kenney file, pitch, volume)
TAKEN = {
    "swing1": ("rpg/knife_slice", 0.8, 0.7), "swing2": ("rpg/knife_slice_2", 0.75, 0.7), "axe": ("rpg/chop", 0.7, 1.0),
    "punch": ("impact/Audio/impactPunch_medium_001", 1.0, 0.8), "bow": ("impact/Audio/impactWood_light_002", 1.3, 0.7),
    "hit1": ("impact/Audio/impactSoft_medium_000", 1.1, 0.8), "hit2": ("impact/Audio/impactSoft_medium_002", 1.0, 0.8),
    "bone1": ("impact/Audio/impactWood_medium_000", 1.35, 0.7), "bone2": ("impact/Audio/impactWood_medium_002", 1.2, 0.7),
    "bone3": ("impact/Audio/impactPlank_medium_001", 1.3, 0.7), "ice": ("impact/Audio/impactGlass_medium_001", 0.9, 0.9),
    "dash": ("rpg/cloth_3", 1.1, 1.0), "slam": ("impact/Audio/impactPlate_heavy_001", 0.55, 1.0), "quake": ("impact/Audio/impactMining_001", 0.5, 1.0),
    "bell": ("impact/Audio/impactBell_heavy_001", 0.5, 1.0), "hurt": ("impact/Audio/impactPunch_heavy_002", 0.85, 1.0),
    "tap": ("impact/Audio/impactMining_003", 1.6, 0.4), "open": ("rpg/book_flip_1", 1.0, 0.8), "equip": ("rpg/metal_latch", 1.0, 0.9),
    "loot": ("rpg/handle_coins", 0.9, 1.0), "block": ("impact/Audio/impactPlate_medium_002", 0.8, 0.8),
}


def ffmpeg(args, name):
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", *args, "-ac", "1", "-ar", "44100", "-c:a", "libvorbis", "-q:a", "3",
                    os.path.join(OUT, name + ".ogg")], check=True)


def make(name):
    samples = MADE[name]()
    top = max(abs(v) for v in samples)
    goal = 0.5 if name.startswith("music") else 0.75
    path = os.path.join(tempfile.gettempdir(), "snd_" + name + ".wav")
    with wave.open(path, "wb") as w:
        w.setparams((1, 2, RATE, 0, "NONE", ""))
        w.writeframes(array.array("h", (int(v / top * goal * 32767) for v in samples)).tobytes())
    ffmpeg(["-i", path], name)
    os.remove(path)


def take(name):
    file, pitch, vol = TAKEN[name]
    ffmpeg(["-i", os.path.join(SRC, file + ".ogg"), "-af", f"asetrate=44100*{pitch},aresample=44100,volume={vol}"], name)


os.makedirs(OUT, exist_ok=True)
for n in MADE:
    make(n)
with ThreadPoolExecutor(3) as pool:
    list(pool.map(take, TAKEN))
print(len(MADE) + len(TAKEN), "sounds")
