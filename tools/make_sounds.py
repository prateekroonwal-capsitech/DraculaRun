"""Makes the game's sound files from the free recordings listed in docs/DOWNLOADS.md.
Needs numpy and ffmpeg; Blender's Python has numpy:
    "<Blender>/python/bin/python.exe" tools/make_sounds.py <folder with the unpacked downloads>
The balance is baked in here (level() sets how loud each one is on a phone speaker), so the game plays them all at 0 dB.
Everything is seeded: same recordings, same files."""
import glob, os, subprocess, sys
import numpy as np

SRC, OUT = sys.argv[1], os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "game", "assets", "audio")
SR = 44100
rnd = np.random.default_rng(7)

def load(name, a=0.0, b=None, speed=1.0):
    """Seconds a..b of a recording, mono; speed 2 = twice as fast and an octave up."""
    p = glob.glob(os.path.join(SRC, "**", glob.escape(name)), recursive=True)[0]
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", p, "-ac", "1", "-ar", str(SR), "-f", "f32le", "-"], capture_output=True, check=True).stdout
    x = np.frombuffer(raw, np.float32).astype(float)[int(a * SR):None if b is None else int(b * SR)]
    return x if speed == 1.0 else np.interp(np.arange(0, len(x) - 1, speed), np.arange(len(x)), x)

def band(x, lo=0.0, hi=20000.0):
    """Keeps lo..hi Hz with soft edges."""
    f = np.fft.rfftfreq(len(x), 1 / SR); k = 1 / (1 + (np.maximum(f, 1e-9) / hi) ** 6)
    if lo: k = k / (1 + (lo / np.maximum(f, 1e-9)) ** 6)
    return np.fft.irfft(np.fft.rfft(x) * k, len(x))

def fade(x, a=0.004, b=0.03):
    x = x.copy(); i, o = int(a * SR), min(int(b * SR), len(x))
    if i: x[:i] *= np.linspace(0, 1, i)
    if o: x[-o:] *= np.linspace(1, 0, o) ** 2
    return x

def mix(*parts):
    """(sound, start second, gain) laid over each other."""
    out = np.zeros(max(int(t * SR) + len(x) for x, t, g in parts))
    for x, t, g in parts: out[int(t * SR):int(t * SR) + len(x)] += x * g
    return out

def one(x): return x / (np.abs(x).max() + 1e-9)

def loud(x):
    """dB of the loudest 0.1 s, without what a phone speaker cannot play (under 300 Hz)."""
    y = band(np.concatenate([np.zeros(2000), x, np.zeros(2000)]), 300) ** 2; n = min(4410, len(y))
    return 10 * np.log10(np.convolve(y, np.ones(n) / n, "valid").max() + 1e-12)

def level(x, db, peak=-2.0):
    x = x * 10 ** ((db - loud(x)) / 20); top = 10 ** (peak / 20)
    return np.where(np.abs(x) > top * .7, np.sign(x) * top * (.7 + .3 * np.tanh((np.abs(x) / top - .7) / .3)), x)   # rounds off what is too loud

def box(note, secs=1.1):
    """One tooth of a music box (note 0 = G5): the tone, its overtones, the pluck."""
    f = 783.99 * 2 ** (note / 12); t = np.arange(int(secs * SR)) / SR
    x = sum(a * np.sin(2 * np.pi * f * k * t) * np.exp(-t / d) for k, a, d in ((1, 1, .42), (2.0, .3, .2), (3.01, .16, .11), (5.4, .1, .035)) if f * k < 16000)
    return fade(x + band(rnd.normal(size=len(t)), 2500, 9000) * .12 * np.exp(-t / .004), .001, .15)

def grains(pool, secs, size, hop):
    """A seamless loop: short pieces of the recordings, laid over each other round a ring."""
    n = int(secs * SR); out = np.zeros(n); w = np.hanning(int(size * SR))
    for at in range(0, n, int(hop * SR)):
        x = pool[rnd.integers(len(pool))]; s = rnd.integers(0, max(1, len(x) - len(w))); g = np.resize(x[s:s + len(w)], len(w)) * w
        np.add.at(out, (np.arange(len(w)) + at) % n, g / (np.sqrt(np.mean(g ** 2)) + 1e-6) * rnd.uniform(.75, 1.1))
    return out

def save(name, x, quality=4):
    p = os.path.join(OUT, name); os.makedirs(os.path.dirname(p), exist_ok=True); ch = 1 if x.ndim == 1 else 2
    codec = ["-c:a", "libvorbis", "-q:a", str(quality)] if p.endswith(".ogg") else ["-c:a", "pcm_s16le"]
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", str(ch), "-i", "-", *codec, "-map_metadata", "-1", "-bitexact", p], input=x.astype(np.float32).tobytes(), check=True)
    m = x if ch == 1 else x.mean(1)
    print("%-26s %6.2f s  loud %6.1f dB  peak %5.1f dB  %5d KB" % (name, len(x) / SR, loud(m), 20 * np.log10(np.abs(x).max()), os.path.getsize(p) // 1024))

# ── Him ───────────────────────────────────────────────────────────────────
for i, (n, a, b) in enumerate((("05", .0, .16), ("07", .01, .17), ("08", .0, .16), ("01", .02, .16))):   # soft boot on stone
    s = one(load("footstep%s.ogg" % n, a, b, 1.2)); save("sfx/step_%d.wav" % (i + 1), level(fade(s + band(s, 1200, 6000) * 1.6, .002, .05), -29))
save("sfx/cloak.wav", level(fade(mix((one(load("cloth4.ogg", 0, None, .9)), 0, 1), (one(load("cloth2.ogg")), .03, .5)), .02, .1), -29))
save("sfx/tss.wav", level(fade(band(load("steam hisses - Marker #1.wav", 0, .42), 1500, 11000), .004, .3), -20))
save("sfx/sigh.wav", level(fade(load("ghostbreath.flac", .35, 2.3, 1.45), .12, .55), -21))
hiss = band(load("steam hisses - Marker #1.wav", .02, .5), 900, 9000); save("sfx/burn_hiss.ogg", level(grains([hiss], 2.0, .16, .04), -21))

# ── The sun ───────────────────────────────────────────────────────────────
rock = [band(one(load(*a)), 220, 5000) for a in (("stone_door.ogg", .15, 1.4, 2.2), ("move_boulder.ogg", 0, .66, 2.4), ("stone_rock_or_wood_moved.mp3", .02, .44, 3.0))]
grit = [band(load("scratch_00%d.ogg" % i), 1500, 6000) for i in (1, 2)]
save("sfx/stone_slide.ogg", level(one(grains(rock, 2.4, .14, .045)) + one(grains(grit, 2.4, .05, .06)) * .14, -25))
save("sfx/note.wav", level(box(0, .8), -23))                                   # the sun's notes and the moons: pitched in the game
save("sfx/chime.wav", level(mix(*((box(n), i * .075, g) for i, (n, g) in enumerate(((0, .7), (4, .75), (7, .8), (12, 1))))), -18))

# ── The door, the win ─────────────────────────────────────────────────────
save("sfx/door_creak.wav", level(fade(mix((one(load("creak1.ogg", .1, None, .72)), 0, 1), (one(load("doorOpen_2.ogg", .04, .7, .9)), 0, .35)), .01, .15), -19))
save("sfx/door_thud.wav", level(fade(mix((one(load("doorClose_4.ogg", .05, None, .8)), 0, 1), (one(load("boulder_drop.ogg", .02, None, 1.4)), 0, .5)), .002, .2), -14))
save("sfx/door_rattle.wav", level(fade(mix((one(load("metalLatch.ogg", .03, .2)), 0, .8), (one(load("doorClose_2.ogg", .02, .16)), .02, .6), (one(load("metalLatch.ogg", .03, .2, 1.15)), .1, .6)), .002, .05), -20))
pizz = {n: fade(one(load("jingles_PIZZA%02d.ogg" % j, a, b)), .002, .12) for n, j, a, b in ((-5, 8, .0, .12), (-3, 8, .13, .57), (-1, 5, .0, .13), (0, 10, .36, .8), (3, 16, .12, .46), (-15 + 1, 5, .13, .54), (-8, 0, .12, .49), (-7, 1, .59, 1.0))}
def pluck(note):
    """A plucked string (0 = G4), from the nearest recorded note."""
    near = min(pizz, key=lambda k: abs(k - note)); x = pizz[near]; return fade(np.interp(np.arange(0, len(x) - 1, 2 ** ((note - near) / 12)), np.arange(len(x)), x), .002, .08)
tune = [(-5, 0), (-3, .13), (-1, .26), (0, .39), (4, .6), (7, .73), (12, .92)]
save("sfx/win_tune.wav", level(fade(mix(*((pluck(n), t, .8) for n, t in tune), *((box(n), t, .32) for n, t in tune[3:]), *((pluck(n), .92, .6) for n in (0, 4, 7)), (box(16, 1.6), .92, .22), (box(7, 1.6), .92, .22)), .001, .5), -15))
flap = one(band(load("wings_flap_large.ogg", 0, .42, 2.6), 150)); beats = np.cumsum(rnd.uniform(.055, .085, 15))
save("sfx/wings.wav", level(fade(mix(*((flap, t, g) for t, g in zip(beats, np.linspace(1, .15, 15) * rnd.uniform(.7, 1, 15)))), .002, .2), -21))

# ── The street, the menus ─────────────────────────────────────────────────
save("sfx/crow.wav", level(fade(mix((one(load("crow_caw.wav", 0, None, 1.05)), 0, 1), (one(load("crow_caw.wav", 0, None, 1.16)), .46, .6)), .01, .1), -22))
save("sfx/shutter.wav", level(fade(mix((one(load("chop.ogg", .04)), 0, .7), (one(load("bookPlace1.ogg", .1)), .1, 1), (one(load("creak3.ogg", .05, .2, 1.3)), 0, .2)), .002, .1), -21))
save("sfx/tap.wav", level(fade(mix((one(load("chop.ogg", .05, .12, 1.9)), 0, 1), (box(12, .09), 0, .18)), .001, .03), -24))
wind = load("wind woosh loop.ogg"); n = len(wind); t = np.arange(4 * n) / (4 * n)   # 4 rounds of it over 3 slower ones: it repeats only every 24 s
slow = np.interp(np.arange(4 * n) * .75 % n, np.arange(n), wind); save("music/night_wind.ogg", level(np.tile(wind, 4) * (.55 + .45 * np.sin(2 * np.pi * (2 * t + .3))) + slow * (.7 + .3 * np.sin(2 * np.pi * t)), -37), 2)
bar = [(-12, 0), (-9, 2), (-5, 4), (-6, 5), (-12, 8), (-9, 10), (-5, 12), (-4, 13), (-5, 14)]   # tiptoe in G minor, 16 steps of 0.21 s
ring = np.zeros(int(16 * .21 * SR))
for note, step in bar: x = pluck(note); ring[(np.arange(len(x)) + int(step * .21 * SR)) % len(ring)] += x
save("music/plucked.ogg", level(ring, -21))
p = glob.glob(os.path.join(SRC, "**", "musicbox1_spooky_waltz.ogg"), recursive=True)[0]
w = np.frombuffer(subprocess.run(["ffmpeg", "-v", "error", "-i", p, "-ac", "2", "-ar", str(SR), "-f", "f32le", "-"], capture_output=True, check=True).stdout, np.float32).reshape(-1, 2)
save("music/night_waltz.ogg", w * 10 ** ((-22 - loud(w.mean(1).astype(float)[:20 * SR])) / 20), 3)
