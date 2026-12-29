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
# He burns (tss and burn_hiss are the old sounds, kept but not played): a flame catches him, then a fire that crackles and sizzles.
match = band(one(load("ignition.flac")), 250, 11000); puff = band(one(load("flame_0.ogg")), 180, 5000); logs = band(load("fire-1.wav"), 1200)
save("sfx/sun_catch.wav", level(fade(mix((one(puff), 0, .7), (one(match[int(.18 * SR):int(.88 * SR)]), .01, 1)), .003, .22), -17, -6))
pops = []; heard = np.abs(logs)
while len(pops) < 9:   # the loudest snaps of the wood
    k = max(int(heard.argmax()), 90); pops.append(fade(one(logs[k - 90:k + 1700]), .001, .03)); heard[max(k - 2600, 0):k + 2600] = 0
def scatter(secs, count, speeds, gains):
    """`count` snaps at random places of a loop."""
    n = int(secs * SR); out = np.zeros(n)
    for _ in range(count):
        p = pops[rnd.integers(len(pops))]; p = np.interp(np.arange(0, len(p) - 1, rnd.uniform(*speeds)), np.arange(len(p)), p)
        np.add.at(out, (np.arange(len(p)) + rnd.integers(n)) % n, p * rnd.uniform(*gains))
    return out
flame = one(grains([match[int(.3 * SR):int(.74 * SR)]], 3.0, .2, .05)) * .55 + one(grains([puff], 3.0, .24, .08)) * .3
save("sfx/burn_fire.ogg", level(flame + scatter(3.0, 260, (1.5, 2.4), (.05, .22)) + scatter(3.0, 15, (.85, 1.2), (.45, .8)), -16, -6))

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
def tune(track, semitones, a=0.0, b=None, joint=0.0):
    """Seconds a..b of a piece of music, in stereo, `semitones` higher and faster: all tunes share the notes of G, as the game's own sounds.
    joint: the end runs over into what the piece plays before that second, so that it can go on from there."""
    p = glob.glob(os.path.join(SRC, "**", glob.escape(track) + ".ogg"), recursive=True)[0]
    w = np.frombuffer(subprocess.run(["ffmpeg", "-v", "error", "-i", p, "-ac", "2", "-ar", str(SR), "-f", "f32le", "-"], capture_output=True, check=True).stdout, np.float32).reshape(-1, 2).astype(float)
    x = w[int(a * SR):None if b is None else int(b * SR)].copy(); n = int(.03 * SR); k = np.linspace(0, 1, n)[:, None]
    if joint: x[-n:] = x[-n:] * (1 - k) + w[int(joint * SR) - n:int(joint * SR)] * k
    at = np.arange(0, len(x) - 1, 2 ** (semitones / 12)); x = np.stack([np.interp(at, np.arange(len(x)), x[:, c]) for c in (0, 1)], 1)
    x = x * 10 ** ((-27.5 - 10 * np.log10(np.mean(band(x.mean(1), 300) ** 2))) / 20); top = 10 ** (-2 / 20)                       # as loud as each other on average
    return np.where(np.abs(x) > top * .7, np.sign(x) * top * (.7 + .3 * np.tanh((np.abs(x) / top - .7) / .3)), x)
save("music/night_waltz.ogg", np.concatenate([tune("apparitions_ball_piano", -2), tune("apparitions_ball", -2)]), 3)      # the map: a waltz for a ghostly ballroom, on the piano, then on the harpsichord
save("music/town_tune.ogg", tune("trouble in the garden", -1, 16.155, 88.155, 32.155), 2)   # levels in the town: tiptoeing past the guards; its .import goes on from 16 s (16.95 s, a semitone lower), after the soft beginning
save("music/village_tune.ogg", tune("deliberate_concealment", 1, 0, 156.2), 2)              # levels in the villages: plucked strings, celesta, piccolo

# ── The guard, hiding, the bite, the key ──────────────────────────────────
def glide(freqs, secs, decay=9.0):
    """A tone that slides through `freqs` (Hz, evenly spaced in time)."""
    n = int(secs * SR); f = np.interp(np.linspace(0, 1, n), np.linspace(0, 1, len(freqs)), freqs); return fade(np.sin(2 * np.pi * np.cumsum(f) / SR), .008, secs * .4)
def hum(freqs, secs, nose):
    """A hummed voice: a buzz that slides through `freqs`, coloured by the nose: (Hz, width, loudness)."""
    n = int(secs * SR); f = np.interp(np.linspace(0, 1, n), np.linspace(0, 1, len(freqs)), freqs) * (1 + .008 * np.sin(np.arange(n) / SR * 35)); turn = np.cumsum(f) / SR
    x = sum(np.sin(2 * np.pi * k * turn) / k for k in range(1, 22)) + rnd.normal(size=n) * .03; hz = np.fft.rfftfreq(n, 1 / SR)
    return np.fft.irfft(np.fft.rfft(x) * sum(a / (1 + ((hz - c) / w) ** 2) for c, w, a in nose), n)
def wood(hz): t = np.arange(int(.2 * SR)) / SR; return sum(a * np.sin(2 * np.pi * hz * k * t) * np.exp(-t * d) for k, a, d in ((1, 1, 38), (1.62, .6, 55), (2.4, .35, 80), (4.1, .2, 130)))
for i, (n, a, b) in enumerate((("02", .0, .2), ("03", .0, .2))):   # nailed boots, and his lantern squeaks
    s = one(load("footstep%s.ogg" % n, a, b, .86)); save("sfx/guard_step_%d.wav" % (i + 1), level(fade(mix((s + band(s, 700, 3500) * 1.2, 0, 1), (one(band(load("metalClick.ogg", 0, .12, 1.5), 2500)), .05, .1 + .06 * i)), .002, .06), -25))
save("sfx/hm.wav", level(fade(mix((band(rnd.normal(size=int(.06 * SR)), 500, 2500) * .05, 0, 1), (one(hum([148, 136, 142, 200, 236], .44, ((290, 90, 1), (980, 220, .5), (2250, 320, .22)))), .03, 1)), .02, .12), -20))
saw = np.arange(int(.95 * SR)) / SR; rasp = (1 - (saw * np.interp(saw, [0, .95], [25, 36])) % 1) ** 2   # in: a rasp; out: a whistle through the lips
save("sfx/snore.wav", level(fade(mix((one(band(rnd.normal(size=len(saw)), 260, 1500) * rasp) * np.sin(np.pi * saw / .95) ** .7, 0, 1), (one(band(rnd.normal(size=int(.7 * SR)), 1100, 3200)) * np.hanning(int(.7 * SR)), 1.15, .3), (glide([1250, 1500, 1050], .7) * np.hanning(int(.7 * SR)), 1.15, .16)), .05, .1), -25))
save("sfx/spotted.wav", level(fade(mix((pluck(-12), 0, .9), *((pluck(n), t, 1) for n, t in ((0, 0), (6, .07), (13, .14))), (pluck(7), .14, .7), (one(load("boulder_drop.ogg", .02, .3, 1.7)), 0, .35)), .002, .15), -16))
straw = np.zeros(int(.55 * SR))
for at in np.sort(rnd.uniform(0, .5, 70)): k = int(rnd.uniform(.004, .02) * SR); i = int(at * SR); straw[i:i + k] += rnd.normal(size=k) * np.exp(-np.arange(k) / (k * .3)) * rnd.uniform(.3, 1)
save("sfx/rustle.wav", level(fade(mix((one(band(straw, 1800, 9000)), 0, 1), (one(load("cloth3.ogg", 0, .5, 1.1)), .02, .8)), .01, .15), -21))
save("sfx/knock.wav", level(fade(mix((one(wood(310)), 0, 1), (one(wood(350)), .13, .7), (one(load("chop.ogg", .04, None, .8)), 0, .5), (one(load("cloth2.ogg")), .06, .35)), .001, .1), -20))
gulp = mix((glide([430, 190], .075), 0, 1), (glide([170, 250, 560], .1), .1, .9))
save("sfx/bite.wav", level(fade(mix((one(load("knifeSlice.ogg", 0, .25, 1.5)), 0, .5), (one(load("chop.ogg", .04, None, 1.5)), .05, 1), (one(load("chop.ogg", .04, None, 1.9)), .11, .6), (gulp, .34, .55), (gulp, .62, .42)), .002, .08), -17))
save("sfx/key.wav", level(fade(mix((one(load("handleCoins2.ogg", 0, .55, 1.25)), 0, .8), (one(load("metalClick.ogg", 0, None, 1.3)), .02, .5), *((box(n, .7), t, .5) for n, t in ((7, .06), (12, .15), (16, .24)))), .002, .2), -18))
save("sfx/clank.wav", level(fade(mix((one(load("metalLatch.ogg", .03, .3)), 0, 1), (one(load("metalPot1.ogg", 0, .5, 1.5)), .3, .7), (one(load("metalClick.ogg", 0, None, .8)), .3, .8), (one(load("metalPot1.ogg", 0, .35, 1.8)), .47, .25)), .002, .15), -17))

# ── The street, the map ──────────────────────────────────────────────────
def hoot(secs, hz): n = int(secs * SR); t = np.arange(n) / SR; return (np.sin(2 * np.pi * np.cumsum(hz * (1 + .05 * np.sin(np.pi * t / secs))) / SR) + .16 * np.sin(4 * np.pi * np.cumsum(hz * (1 + .05 * np.sin(np.pi * t / secs))) / SR) + one(band(rnd.normal(size=n), 250, 900)) * .14) * np.sin(np.pi * t / secs) ** .6
save("sfx/owl.wav", level(fade(mix((hoot(.2, 355), 0, .7), (hoot(.52, 345), .34, 1)), .02, .1), -22))
save("sfx/flutter.wav", level(fade(mix((one(load("cloth1.ogg", 0, .5, .8)), 0, 1), (one(load("cloth3.ogg", 0, .5, .75)), .28, .6)), .02, .2), -23))
save("sfx/paws.wav", level(fade(mix(*((one(load("footstep0%d.ogg" % (k % 3 + 2), 0, .06, 2.1)), k * .085 + (.02 if k % 2 else 0), 1 - k * .1) for k in range(8))), .001, .05), -25))
save("sfx/candle.wav", level(fade(mix((one(band(load("steam hisses - Marker #1.wav", .02, .24, .55), 180, 2600)), 0, 1), (box(12, .3), .06, .16)), .04, .2), -27))
links = zip(np.sort(rnd.uniform(0, .42, 10)), rnd.uniform(.8, 1.5, 10), rnd.uniform(.4, .9, 10))
save("sfx/chain.wav", level(fade(mix(*((one(load("metalClick.ogg", 0, None, r)), t, g) for t, r, g in links), (one(load("metalPot1.ogg", 0, .5, .8)), .5, .9), (one(load("metalLatch.ogg", .03, .3, .8)), .5, .8)), .002, .2), -21))

# ── The iron gates the sun opens ─────────────────────────────────────────
save("sfx/gate_open.wav", level(fade(mix((one(load("metalLatch.ogg", .03, .3, .9)), 0, .8), (one(load("creak2.ogg", 0, .8, 1.1)), .08, 1), (box(7, .6), .3, .22)), .002, .15), -20))
save("sfx/gate_close.wav", level(fade(mix((one(load("creak3.ogg", 0, .5, .9)), 0, .5), (one(load("metalPot2.ogg", 0, .4, .7)), .24, .9), (one(load("boulder_drop.ogg", .02, .4, 1.3)), .24, .6)), .002, .15), -19))

# ── The drops of blood ───────────────────────────────────────────────────
save("sfx/drop.wav", level(fade(mix((one(load("drop_001.ogg", 0, .2)), 0, 1), (glide([430, 1150], .06), .01, .35), (box(0, .4), .03, .5)), .001, .12), -24))
