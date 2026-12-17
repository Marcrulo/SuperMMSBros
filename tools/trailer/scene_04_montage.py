"""Scene 4 (0:15.8-0:22.4): the gameplay montage - six quick shots, cut where the reference cuts.

1. a wide four-fighter scrap on MMS that pushes in (capture 4p_mms)
2. the castle at sunset, a fighter sailing over it (stage art)
3. a big hit, close: Henrik's KO on Magnus (capture sunset_magnus_henrik)
4. Trine and Mette trading blows up close (hand-built on the Cafe Station plate)
5. a dark, graded Lindevej: Gitte's chainsaw sends Fidusen flying (capture lindevej_fidusen_gitte)
6. Fidusen pops up in front of the camera, tilting his head, a blurred fight behind (capture 4p_fc)
"""
import math

from PIL import Image, ImageChops, ImageDraw

from common import (StageCam, W, H, add_light, background, clamp, ease_in_out, ease_out, footage, glow, lerp,
                    move_frame, move_length, paste_sprite, phase, portrait, sprite_frame, anim, white)

START, END = 15.8, 22.4

# shot starts in scene seconds (reference cuts at 17.3, 18.53, 19.45, 20.3, 21.25)
T_CASTLE, T_HIT, T_TRADE, T_DARK, T_FIDUSEN = 1.5, 2.73, 3.65, 4.5, 5.45


# ---------- effects ----------

def flash(lt: float, at: float, dur: float) -> float:
    """1 at `at`, fading to 0 over `dur`; 0 before."""
    return 0.0 if lt < at else 1 - phase(lt, at, at + dur)


def spark(img: Image.Image, x: float, y: float, size: float, amount: float, color=(255, 240, 190)) -> None:
    """A hit spark: an eight-pointed star of light, additive."""
    if amount <= 0:
        return
    light = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(light)
    pts = []
    for i in range(16):
        a = i * math.pi / 8 + 0.2
        r = size * (1.0 if i % 2 == 0 else 0.28) * (1.25 if i % 4 == 0 else 1.0)
        pts.append((x + r * math.cos(a), y + r * math.sin(a)))
    d.polygon(pts, fill=(*color, int(255 * clamp(amount))))
    lit = glow(light, size * 0.25, 1.8)
    lit.alpha_composite(light)
    add_light(img, lit)


def grade(img: Image.Image, mul=(0.5, 0.58, 0.72), vignette: float = 0.55) -> None:
    """Darken toward a cold night look, with a vignette."""
    r, g, b, a = img.split()
    r, g, b = (c.point(lambda v, m=m: int(v * m)) for c, m in zip((r, g, b), mul))
    out = Image.merge("RGBA", (r, g, b, a))
    if vignette:
        mask = _vignette()
        out = ImageChops.multiply(out.convert("RGB"), mask).convert("RGBA")
    img.paste(out)


_VIG = None


def _vignette() -> Image.Image:
    global _VIG
    if _VIG is None:
        small = Image.new("L", (192, 108))
        px = small.load()
        for y in range(108):
            for x in range(192):
                dx, dy = (x - 96) / 96, (y - 54) / 54
                px[x, y] = int(255 * clamp(1.15 - 0.55 * (dx * dx + dy * dy)))
        _VIG = small.resize((W, H), Image.BILINEAR).convert("RGB")
    return _VIG


# ---------- shot 2: the castle ----------

def _castle(img: Image.Image, lt: float) -> None:
    bg = background("slot_sunset", int(W * 1.3), int(H * 1.3))
    p = ease_in_out(phase(lt, 0, T_HIT - T_CASTLE))
    x = lerp(0, bg.width - W, p)
    y = lerp(bg.height - H, (bg.height - H) * 0.6, p)
    img.paste(bg.crop((int(x), int(y), int(x) + W, int(y) + H)))
    # Kim, launched, sails over the castle with a trail of puffs
    fly = phase(lt, 0.15, 1.15)
    if 0 < fly < 1:
        fx, fy = lerp(-80, W + 80, fly), lerp(520, 140, fly) - 260 * math.sin(fly * math.pi) * 0.3
        d = ImageDraw.Draw(img)
        for i in range(1, 7):
            q = fly - i * 0.025
            if q > 0:
                px, py = lerp(-80, W + 80, q), lerp(520, 140, q) - 260 * math.sin(q * math.pi) * 0.3
                r = 6 + i * 2.5
                d.ellipse([px - r, py - r, px + r, py + r], fill=(255, 245, 225, 200 - i * 25))
        spr = sprite_frame("kim", "hurt", lt, 10)
        paste_sprite(img, spr, 5, fx, fy + 60, flip=True)


# ---------- shot 4: Trine and Mette trading ----------

# (char, x, facing)
TRINE, METTE = ("trine", 252, -1), ("mette", 226, 1)
TRADE_SLOW = 1.25
T_TRINE_SWING, T_METTE_SWING = 0.02, 0.34        # shot seconds
TRINE_HIT_AT = T_TRINE_SWING + 0.14               # when each swing connects
METTE_HIT_AT = T_METTE_SWING + 0.12


def _trade(img: Image.Image, lt: float) -> None:
    shake = 6 * max(0.0, 1 - abs(lt - TRINE_HIT_AT) / 0.06) + 9 * max(0.0, 1 - abs(lt - METTE_HIT_AT) / 0.07)
    zoom = lerp(3.0, 3.15, phase(lt, 0, T_DARK - T_TRADE))
    cam = StageCam("cafe_station", 240 + shake * math.sin(lt * 90) * 0.15, 165, zoom)
    cam.back(img)

    # Mette: hit by Trine's tilt, slides back, then answers with her own
    mx = METTE[1] - 6 * ease_out(phase(lt, TRINE_HIT_AT, TRINE_HIT_AT + 0.15))
    if TRINE_HIT_AT <= lt < T_METTE_SWING:
        m = sprite_frame("mette", "hurt", lt - TRINE_HIT_AT, 14)
    elif lt >= T_METTE_SWING:
        m = move_frame("mette", "side_tilt", lt - T_METTE_SWING, slow=TRADE_SLOW)
    else:
        m = sprite_frame("mette", "idle", lt, 8)
    # Trine: swings first, then gets launched up and away
    tx, ty = TRINE[1], 192
    if lt >= METTE_HIT_AT:
        k = lt - METTE_HIT_AT
        tx += 120 * k
        ty -= 160 * k - 90 * k * k
        t_spr = sprite_frame("trine", "hurt", k, 14)
    elif lt >= T_TRINE_SWING:
        t_spr = move_frame("trine", "side_tilt", lt - T_TRINE_SWING, slow=TRADE_SLOW)
    else:
        t_spr = sprite_frame("trine", "idle", lt, 8)
    cam.fighter(img, m, mx, 192, METTE[2])
    cam.fighter(img, t_spr, tx, ty, TRINE[2])
    cam.front(img)

    sx, sy = cam.to_screen(mx + 4, 178)
    spark(img, sx, sy, 95, flash(lt, TRINE_HIT_AT, 0.12))
    sx, sy = cam.to_screen(TRINE[1] - 2, 176)
    spark(img, sx, sy, 150, flash(lt, METTE_HIT_AT, 0.15), (255, 220, 150))
    white(img, 0.3 * flash(lt, METTE_HIT_AT, 0.08))


# ---------- shot 6: Fidusen in front of the camera ----------

def _fidusen(img: Image.Image, lt: float) -> None:
    footage(img, "4p_fc", 6.0, lt, (960, 430, 1.35), (1000, 420, 1.45), dur=END - START - T_FIDUSEN, blur=3)
    p = portrait("fidusen")
    z = 5
    pim = p.resize((p.width * z, p.height * z), Image.NEAREST)
    # pops up from below with a little overshoot, then tilts his head one way and the other
    rise = phase(lt, 0, 0.22)
    settle = 40 * math.sin(phase(lt, 0.22, 0.42) * math.pi)
    top = lerp(H + 50, 80, ease_out(rise)) - settle
    tilt = 7 * math.sin(phase(lt, 0.45, 0.75) * math.pi) - 8 * math.sin(phase(lt, 0.8, 1.15) * math.pi)
    tilt += 2 * math.sin(lt * 9) * (lt > 0.2)
    if tilt:
        pim = pim.rotate(tilt, Image.NEAREST, expand=True, center=None)
    img.alpha_composite(pim, (int(W / 2 - pim.width / 2 - 60), int(top)))


# ---------- the scene ----------

def draw(t: float, img: Image.Image) -> None:
    if t < T_CASTLE:
        footage(img, "4p_mms", 11.6, t, (960, 450, 1.3), (900, 440, 1.7), dur=T_CASTLE)
    elif t < T_HIT:
        _castle(img, t - T_CASTLE)
    elif t < T_TRADE:
        lt = t - T_HIT
        footage(img, "sunset_magnus_henrik", 7.6, lt, (1120, 560, 1.7), (1100, 600, 2.0), dur=T_TRADE - T_HIT)
    elif t < T_DARK:
        _trade(img, t - T_TRADE)
    elif t < T_FIDUSEN:
        lt = t - T_DARK
        footage(img, "lindevej_fidusen_gitte", 33.4, lt, (960, 520, 1.7), (860, 470, 1.45), dur=T_FIDUSEN - T_DARK)
        grade(img)
        spark(img, 820, 560, 170, flash(lt, 0.22, 0.14), (220, 235, 255))   # the chainsaw hit
    else:
        _fidusen(img, t - T_FIDUSEN)
