#!/usr/bin/env python3
"""Makes every sound in the game from scratch. Run: python3 tools/make_sounds.py"""
import math, random, struct, wave, os

RATE = 44100
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "audio")


def save(name, data, peak=0.85):
    top = max(1e-9, max(abs(x) for x in data))
    fade = min(200, len(data))
    for i in range(fade):
        data[-1 - i] *= i / fade
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as f:
        f.setnchannels(1); f.setsampwidth(2); f.setframerate(RATE)
        f.writeframes(b"".join(struct.pack("<h", int(x / top * peak * 32767)) for x in data))


def struck(modes, length, click=0.3, click_ms=1.2, seed=0):
    """A small hard object: a few ringing modes and a tick of noise."""
    r = random.Random(seed)
    n = int(length * RATE)
    out = [0.0] * n
    for freq, amp, decay in modes:
        phase = r.uniform(0, 0.6)
        w = 2 * math.pi * freq / RATE
        for i in range(n):
            out[i] += amp * math.exp(-i / RATE / decay) * math.sin(w * i + phase)
    last = 0.0
    for i in range(min(n, int(click_ms * 6 / 1000 * RATE))):
        x = r.uniform(-1, 1)
        last = 0.45 * last + 0.55 * x
        out[i] += click * (x - last * 0.4) * math.exp(-i / RATE / (click_ms / 1000))
    for i in range(min(n, 24)):
        out[i] *= i / 24
    return out


def mix(*parts):
    n = max(int(at * RATE) + len(d) for at, d, _ in parts)
    out = [0.0] * n
    for at, d, gain in parts:
        s = int(at * RATE)
        for i, x in enumerate(d):
            out[s + i] += x * gain
    return out


def pluck(freq, length, bright=0.5, seed=0):
    """A plucked string with the slow buzz of a veena's bridge."""
    r = random.Random(seed)
    n = int(length * RATE)
    period = RATE / freq
    size = int(period)
    frac = period - size
    buf = [r.uniform(-1, 1) for _ in range(size + 1)]
    for _ in range(3):
        buf = [bright * buf[i] + (1 - bright) * buf[i - 1] for i in range(len(buf))]
    out = []
    prev = 0.0
    loss = 0.9965 if freq < 300 else 0.9952
    for i in range(n):
        a = buf[i % (size + 1)]
        b = buf[(i + 1) % (size + 1)]
        x = a * (1 - frac) + b * frac
        y = loss * (0.62 * x + 0.38 * prev)
        prev = x
        buf[i % (size + 1)] = y
        out.append(math.tanh(x * 1.8) * 0.6 + x * 0.4)
    for i in range(40):
        out[i] *= i / 40
    return out


def room(data, amount=0.22, tail=0.5):
    """A few early echoes and a short tail, like a bare cement room."""
    out = data + [0.0] * int(tail * RATE)
    dry = list(out)
    for delay, gain in ((0.0113, .5), (0.0197, .42), (0.0291, .33), (0.0413, .26), (0.0587, .19), (0.0791, .13), (0.113, .08)):
        d = int(delay * RATE)
        low = 0.0
        for i in range(d, len(out)):
            low = 0.6 * low + 0.4 * dry[i - d]
            out[i] += low * gain * amount * 2.2
    return out


os.makedirs(OUT, exist_ok=True)
for k in range(6):
    r = random.Random(40 + k)
    j = lambda f: f * r.uniform(0.90, 1.12)
    # Cowrie on cowrie: bright porcelain clack.
    save(f"shell_{k}", room(struck([(j(2350), .8, .011), (j(3720), .7, .008), (j(5480), .5, .006), (j(8100), .3, .004)], .09, .35, .8, k), .16, .16))
    # Cowrie on cement: the same shell with a low knock underneath.
    save(f"floor_{k}", room(struck([(j(410), .9, .010), (j(1180), .6, .009), (j(2280), .55, .010), (j(3900), .35, .006)], .11, .5, 1.4, 20 + k), .22, .2))

for k in range(3):
    r = random.Random(90 + k)
    j = lambda f: f * r.uniform(0.94, 1.07)
    save(f"tap_tamarind_{k}", room(struck([(j(760), .9, .012), (j(1690), .5, .008), (j(2900), .2, .004)], .09, .3, 1.2, k), .2, .15))
    save(f"tap_bangle_{k}", room(struck([(j(3150), .7, .050), (j(4870), .5, .036), (j(7300), .3, .020), (j(1200), .25, .008)], .24, .25, .7, k), .2, .15))
    save(f"tap_button_{k}", room(struck([(j(1450), .8, .010), (j(2650), .5, .007), (j(4100), .25, .004)], .08, .35, .9, k), .2, .15))
    save(f"tap_pebble_{k}", room(struck([(j(980), .8, .009), (j(2150), .7, .010), (j(3350), .4, .006)], .09, .5, 1.6, k), .2, .15))

# Hamsadhwani (S R2 G3 P N3) on a low sruti, for the moments that matter.
S = 196.0
note = {"S": S, "R": S * 9 / 8, "G": S * 5 / 4, "P": S * 3 / 2, "N": S * 15 / 8, "s": S * 2, "r": S * 9 / 4, "g": S * 5 / 2, "p": S * 3}


def phrase(text, gap, hold=1.4, gain=.8):
    return room(mix(*[(i * gap, pluck(note[c], hold, .5, i + 3), gain) for i, c in enumerate(text)]), .3, .7)


save("chowka", phrase("GPs", .085), .7)
save("bara", phrase("PNsrg", .080), .7)
save("kadi", phrase("sNP", .075, 1.1), .7)
save("home", phrase("Ps", .12), .7)
save("lost", phrase("GRS", .15, 1.0), .6)
save("turn", room(pluck(note["P"], .9, .35, 9), .3, .4), .35)
save("win", room(mix(*[(t, pluck(note[c], 2.0, .5, i), .8) for i, (t, c) in enumerate(
    [(0, "S"), (.16, "G"), (.32, "P"), (.48, "N"), (.64, "s"), (.96, "N"), (1.12, "P"), (1.28, "s"), (1.60, "r"), (1.76, "g"), (2.24, "s"), (2.26, "S"), (2.28, "P")])]), .35, .9), .8)

# A tanpura drone that loops: Pa, Sa, Sa, low Sa.
loop = 6.4
n = int(loop * RATE)
drone = [0.0] * n
for i, (t, f) in enumerate([(0, S * .75), (1.3, S), (2.3, S), (3.3, S / 2)]):
    for start in (t, t + loop / 2 * 0):
        s = pluck(f, loop * 1.0, .42, 70 + i)
        a = int(start * RATE)
        for k, x in enumerate(s):
            drone[(a + k) % n] += x * min(1.0, k / 900) * .5
save("tanpura", drone + [], .5)
print(len(os.listdir(OUT)), "sounds")
