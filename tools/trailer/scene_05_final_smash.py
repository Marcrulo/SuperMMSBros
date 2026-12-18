"""Scene 5 (0:22.4-0:33.4): the Final Smashes. A glowing orb floats over MMS; Casper breaks it.

1. the orb bobbing under the top platform; Casper jumps up and punches it apart (white)
2. Casper close-up, fire aura, glowing eyes
3. under a blood-red sky he gathers fire in his hands
4. two giant spiralling fire streams sweep the stage: Michael, Gitte and Nina are blown away
5. Michael close-up with the aura, rising
6. Michael's giant hands rain down on Casper and Nina, then one huge hand slaps the stage
7. Gitte close-up, eyes glowing
8. a sandstone pyramid rises out of the ground with Casper stuck in it, only his head out
"""
import math
from functools import lru_cache

from PIL import Image, ImageChops, ImageDraw, ImageFilter

from common import (ASSETS, MAIN_TOP, StageCam, W, H, add_light, anim, aura, clamp, ease_in_out, ease_out, glow,
                    glow_dot, lerp, move_frame, paste_sprite, phase, portrait, scaled, sprite_frame, white)

START, END = 22.4, 33.4

# shot starts in scene seconds (reference cuts at 23.27, 24.07, 24.8, 27.03, 28.03, 30.47, 31.4)
T_CLOSE, T_GATHER, T_FINALE, T_MICHAEL, T_HANDS, T_GITTE, T_PYRAMID = 0.87, 1.67, 2.4, 4.63, 5.63, 8.07, 9.0


# ---------- shared bits ----------

def red_sky(img: Image.Image) -> None:
    """Re-grade what's on img into the dark, blood-red Final Smash look."""
    r, g, b, a = img.split()
    r = r.point(lambda v: int(v * 0.75 + 18))
    g = g.point(lambda v: int(v * 0.22))
    b = b.point(lambda v: int(v * 0.28 + 6))
    img.paste(Image.merge("RGBA", (r, g, b, a)))


@lru_cache(maxsize=None)
def _orb(size: int, hue_shift: int) -> Image.Image:
    """The glowing orb: a shiny sphere with a white four-pointed star."""
    s = size
    im = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    px = im.load()
    for y in range(s):
        for x in range(s):
            dx, dy = (x - s / 2) / (s / 2), (y - s / 2) / (s / 2)
            d2 = dx * dx + dy * dy
            if d2 > 1:
                continue
            # the colour sweeps from magenta to cyan across the ball, shifted by hue_shift
            q = (dx * 0.6 - dy * 0.8 + 1) / 2
            ang = (q * 2.2 + hue_shift / 60.0)
            cr = 0.5 + 0.5 * math.cos(ang * math.pi)
            cb = 0.5 + 0.5 * math.cos(ang * math.pi + 2.2)
            cg = 0.35 + 0.35 * math.cos(ang * math.pi + 4.2)
            shade = 0.55 + 0.45 * (1 - d2) ** 0.5
            hl = max(0.0, 1 - ((dx + 0.35) ** 2 + (dy + 0.4) ** 2) / 0.09)
            px[x, y] = (int(min(255, 255 * (cr * shade + hl))), int(min(255, 255 * (cg * shade + hl))),
                        int(min(255, 255 * (cb * shade + hl))), 255)
    d = ImageDraw.Draw(im)
    c, r1, r2 = s / 2, s * 0.36, s * 0.07
    star = []
    for i in range(8):
        a = i * math.pi / 4
        r = r1 if i % 2 == 0 else r2
        star.append((c + r * math.cos(a), c + r * math.sin(a)))
    d.polygon(star, fill=(255, 255, 255, 235))
    return im


def _portrait_layer(char: str, z: float, x: float, y: float, angle: float = 0.0) -> Image.Image:
    p = portrait(char)
    pim = p.resize((int(p.width * z), int(p.height * z)), Image.NEAREST)
    if angle:
        pim = pim.rotate(angle, Image.NEAREST, expand=True)
    layer = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    layer.alpha_composite(pim, (int(x - pim.width / 2), int(y)))
    return layer


# eyes in portrait pixels (left, right)
EYES = {"casper": ((90, 119), (149, 119)), "michael": ((94, 119), (164, 119)), "gitte": ((80, 136), (148, 128))}


def close_up(img: Image.Image, lt: float, char: str, z: float, x: float, y: float, eyes: float = 0.0,
             angle: float = 0.0, bg=None) -> None:
    """A Final Smash close-up: the portrait in a fire aura, eyes optionally glowing."""
    if bg:
        bg(img, lt)
    aura(img, _portrait_layer(char, z, x, y, angle), lt)
    if eyes > 0 and not angle:
        p = portrait(char)
        x0 = x - p.width * z / 2
        for ex, ey in EYES[char]:
            glow_dot(img, x0 + ex * z, y + ey * z, 7 * z, (255, 240, 150), eyes)
            glow_dot(img, x0 + ex * z, y + ey * z, 3 * z, (255, 255, 235), eyes)


# ---------- 1. the orb ----------

ORB_HIT = 0.62


def _orb_shot(img: Image.Image, lt: float) -> None:
    cam = StageCam("mms", 250, 128, lerp(3.0, 3.25, phase(lt, 0, T_CLOSE)))
    cam.back(img)
    cam.front(img)
    ox, oy = 236 + 6 * math.sin(lt * 5), 118 + 4 * math.sin(lt * 7.3)
    sx, sy = cam.to_screen(ox, oy)
    if lt < ORB_HIT + 0.08:
        o = _orb(300, int(lt * 300))
        glow_dot(img, sx, sy, 150, (255, 160, 255), 0.35)
        img.alpha_composite(o, (int(sx - 150), int(sy - 150)))
    # Casper leaps up from the lower right and punches it
    if lt > 0.3:
        k = phase(lt, 0.3, ORB_HIT)
        cx = lerp(262, ox + 12, ease_out(k))
        cy = lerp(185, oy + 30, ease_out(k))
        spr = move_frame("casper", "up_air", lt - (ORB_HIT - 0.06)) if lt > ORB_HIT - 0.06 else sprite_frame("casper", "jump", lt, 10)
        cam.fighter(img, spr, cx, cy, -1)
    burst = phase(lt, ORB_HIT, T_CLOSE)
    if burst > 0:
        light = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        d = ImageDraw.Draw(light)
        for i in range(14):
            a = i * math.tau / 14 + 0.3
            r0, r1 = 60 + 400 * burst, 200 + 1500 * burst
            d.line([(sx + r0 * math.cos(a), sy + r0 * math.sin(a)), (sx + r1 * math.cos(a), sy + r1 * math.sin(a))],
                   fill=(255, 220, 255, 255), width=int(30 * (1 - burst) + 6))
        lit = glow(light, 12, 2)
        lit.alpha_composite(light)
        add_light(img, lit)
        white(img, ease_in_out(burst) ** 1.5)


# ---------- 2-3. Casper powers up ----------

def _mms_red(img: Image.Image, lt: float, cx=240, cy=150, zoom=1.8) -> StageCam:
    cam = StageCam("mms", cx, cy, zoom)
    cam.back(img)
    cam.front(img)
    red_sky(img)
    return cam


def _gather(img: Image.Image, lt: float) -> None:
    cam = _mms_red(img, lt, 214, 160, lerp(3.4, 3.7, phase(lt, 0, T_FINALE - T_GATHER)))
    layer = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    spr = sprite_frame("casper", "neutral_special_charge", lt, 8)
    sx, sy = cam.to_screen(206, MAIN_TOP)
    paste_sprite(layer, spr, cam.k, sx, sy)
    aura(img, layer, lt, 0.9)
    # sparks of fire drawn in to his hands
    hx, hy = cam.to_screen(214, MAIN_TOP - 22)
    for i in range(18):
        a = i * 2.4 + 0.7
        q = (lt * 1.6 + i * 0.137) % 1.0
        r = 650 * (1 - q)
        glow_dot(img, hx + r * math.cos(a), hy + r * math.sin(a) * 0.7, 10 + 8 * q, (255, 170, 60), 0.9)
    glow_dot(img, hx, hy, 40 + 50 * phase(lt, 0, 0.7), (255, 210, 120), 0.9)


# ---------- 4. the fire streams ----------

STREAM_SPEED = 2.6     # screen widths per second the streams' heads travel... capped at the far side
VICTIMS = [("nina", 232, 0.35), ("michael", 262, 0.55), ("gitte", 300, 0.8)]   # char, world x, when hit (s)


def _stream_y(base: float, x: float, lt: float, sign: int) -> float:
    return base + sign * 70 * math.sin(x / 150 - lt * 9) + 90 * math.sin(lt * 2.2 + sign)


def _finale(img: Image.Image, lt: float) -> None:
    cam = _mms_red(img, lt, 240, 150, 2.0)
    ox, oy = cam.to_screen(176, MAIN_TOP - 20)
    head = ox + (W + 400) * ease_out(phase(lt, 0.0, 0.75))
    fade = 1 - phase(lt, 1.9, 2.23)
    # Casper at the left, arms out
    spr = move_frame("casper", "neutral_special", 0.25)
    layer = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    paste_sprite(layer, spr, cam.k, ox - 20, cam.to_screen(0, MAIN_TOP)[1])
    aura(img, layer, lt, 0.8)
    # the victims: idle until the fire reaches them, then blown up and away
    for char, x, hit_at in VICTIMS:
        vx, vy = x, MAIN_TOP
        if lt >= hit_at:
            k = lt - hit_at
            vx += 160 * k
            vy -= 220 * k - 60 * k * k
            spr = sprite_frame(char, "hurt", k, 14)
        else:
            spr = sprite_frame(char, "idle", lt, 8)
        cam.fighter(img, spr, vx, vy, -1)
    if fade <= 0:
        return
    # two streams of fire balls, quarter size, blurred and added
    q = 4
    lay = Image.new("RGBA", (W // q, H // q), (0, 0, 0, 0))
    d = ImageDraw.Draw(lay)
    for sign in (1, -1):
        x = ox
        while x < min(head, W + 200):
            along = (x - ox) / W
            y = _stream_y(oy, x, lt, sign)
            r = (40 + 110 * along) * (0.8 + 0.2 * math.sin(x * 0.05 + lt * 30))
            for rr, col in ((r, (255, 70, 20, 150)), (r * 0.6, (255, 170, 60, 200)), (r * 0.28, (255, 250, 220, 255))):
                d.ellipse([(x - rr) / q, (y - rr) / q, (x + rr) / q, (y + rr) / q], fill=col)
            x += 28
    lay = lay.filter(ImageFilter.GaussianBlur(3))
    lay.putalpha(lay.getchannel("A").point(lambda v: int(v * fade)))
    big = lay.resize((W, H), Image.BILINEAR)
    add_light(img, glow(big, 30, 1.2))
    add_light(img, big)
    # sparks of impact where the streams meet each victim
    for char, x, hit_at in VICTIMS:
        if hit_at <= lt < hit_at + 0.15:
            sx, sy = cam.to_screen(x, MAIN_TOP - 20)
            glow_dot(img, sx, sy, 120, (255, 255, 220), 1 - (lt - hit_at) / 0.15)


# ---------- 6. the giant hands ----------

@lru_cache(maxsize=None)
def _hand(frame: int) -> Image.Image:
    sheet = Image.open(ASSETS / "fighters/slot_05/hand.png").convert("RGBA")
    fw = sheet.width // 2
    return sheet.crop((frame * fw, 0, (frame + 1) * fw, sheet.height))


# hands raining down: (shot second it lands, world x, size); then one giant slap
RAIN = [(0.1 + i * 0.1, 175 + (i * 0.618 % 1) * 190, 8 + (i * 5) % 3) for i in range(18)]
SLAM = 2.05


def _shake(img: Image.Image, amount: float, lt: float) -> None:
    if amount < 1:
        return
    dx, dy = int(amount * math.sin(lt * 97)), int(amount * math.cos(lt * 71))
    shifted = img.copy()
    img.paste((0, 0, 0, 255), (0, 0, W, H))
    img.paste(shifted, (dx, dy))


def _hands(img: Image.Image, lt: float) -> None:
    cam = _mms_red(img, lt, 250, 140, 1.9)
    k = cam.k
    floor = cam.to_screen(0, MAIN_TOP)[1]
    # Michael summons from the left edge
    layer = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    paste_sprite(layer, move_frame("michael", "neutral_special", 0.2), k, cam.to_screen(158, 0)[0], floor)
    aura(img, layer, lt, 0.6)
    # Casper and Nina, knocked up by every hand that lands near them (and smashed down by the slap)
    for char, wx in (("casper", 250), ("nina", 305)):
        bump = 0.0
        for at, x, _ in RAIN:
            if abs(x - wx) < 45 and 0 <= lt - at < 0.3:
                q = (lt - at) / 0.3
                bump = max(bump, 4 * q * (1 - q) * 220)
        drop = max(0.0, lt - SLAM)
        paste_sprite(img, sprite_frame(char, "hurt", lt + wx, 12), k, cam.to_screen(wx, 0)[0],
                     floor - bump + 4000 * drop * drop, flip=char == "nina")
    # the rain: each hand dives fingers first, hits, then is pulled back up and fades
    shadows = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    sd = ImageDraw.Draw(shadows)
    hands = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    hd = ImageDraw.Draw(hands)
    fx = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    shake = 0.0
    for at, x, hk in RAIN:
        if not at - 0.3 <= lt <= at + 0.3:
            continue
        sx = cam.to_screen(x, 0)[0]
        tilt = ((at * 7.3) % 1 - 0.5) * 36
        h = scaled(_hand(int(at * 10) % 2), int(hk)).rotate(-90 + tilt, Image.NEAREST, expand=True)   # fingers down
        warn = phase(lt, at - 0.3, at)
        sd.ellipse([sx - 90 * warn, floor - 14 * warn, sx + 90 * warn, floor + 14 * warn], fill=(0, 0, 0, int(140 * warn)))
        if lt < at:
            q = phase(lt, at - 0.14, at)
            tip = lerp(-40, floor + 10, q * q)
            alpha = 1.0
        else:
            q = phase(lt, at + 0.12, at + 0.3)
            tip = floor + 10 - 1600 * q * q        # snatched back up
            alpha = 1.0
            f = 1 - phase(lt, at, at + 0.15)
            shake = max(shake, 16 * f)
            if f > 0:
                glow_dot(fx, sx, floor, 160, (255, 250, 220), f)
        if tip < -40:
            continue
        if alpha < 1:
            h.putalpha(h.getchannel("A").point(lambda v: int(v * alpha)))
        top = tip - h.height
        hands.alpha_composite(h, (int(sx - h.width / 2), int(top)))
        if lt < at:   # speed lines above a falling hand
            for j in (-1, 0, 1):
                lx = sx + j * h.width * 0.3
                hd.line([lx, top - 260, lx, top - 30], fill=(255, 255, 255, 120), width=6)
    img.alpha_composite(shadows)
    img.alpha_composite(hands)
    add_light(img, fx)
    # the last one: a giant flat hand comes down over everything
    if lt >= SLAM - 0.45:
        big = scaled(_hand(0), 26)
        q = phase(lt, SLAM - 0.45, SLAM)
        img.alpha_composite(Image.new("RGBA", (W, H), (0, 0, 0, int(150 * q))))
        by = lerp(-big.height, floor - big.height + 60, q ** 3)
        img.alpha_composite(big, (int(cam.to_screen(265, 0)[0] - big.width * 0.55), int(by)))
    if lt >= SLAM:
        f = 1 - phase(lt, SLAM, SLAM + 0.35)
        glow_dot(img, W / 2, floor, 600, (255, 250, 220), f)
        white(img, 0.7 * f)
        shake = max(shake, 45 * f)
    _shake(img, shake, lt)


# ---------- 8. the pyramid ----------

@lru_cache(maxsize=None)
def _pyramid() -> Image.Image:
    return Image.open(ASSETS / "fighters/slot_02/pyramid.png").convert("RGBA")


RISE_AT, RISE_DUR = 0.3, 0.45


def _pyramid_shot(img: Image.Image, lt: float) -> None:
    cam = StageCam("cafe_station", 240, 140, lerp(2.6, 2.8, phase(lt, 0, END - START - T_PYRAMID)))
    cam.back(img)
    red_sky(img)
    floor = cam.to_screen(0, MAIN_TOP)[1]
    k = cam.k
    pyr = scaled(_pyramid(), max(1, k * 2 // 3))
    px = cam.to_screen(268, 0)[0]
    rise = ease_out(phase(lt, RISE_AT, RISE_AT + RISE_DUR))
    shake = 10 * math.sin(lt * 70) * (RISE_AT < lt < RISE_AT + RISE_DUR)
    top = floor - pyr.height * rise
    # Casper, in the pyramid: only his head pokes out of the top
    c_spr = sprite_frame("casper", "hurt" if lt > RISE_AT + RISE_DUR else "idle", lt, 10)
    if lt < RISE_AT:
        cam.fighter(img, c_spr, 268, MAIN_TOP, -1)
    else:
        wiggle = 8 * math.sin(lt * 25) * (lt > RISE_AT + RISE_DUR)
        head = c_spr.crop((0, 0, c_spr.width, int(c_spr.height * 0.4)))   # only his head sticks out
        paste_sprite(img, head, k, px + wiggle, top - k + shake)
        visible = pyr.crop((0, 0, pyr.width, int(pyr.height * rise)))
        img.alpha_composite(visible, (int(px - pyr.width / 2 + shake), int(top)))
    cam.front(img)
    # Gitte at the left, arms up (her up special), in her aura
    layer = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    g_spr = move_frame("gitte", "up_special", min(lt, 0.25))
    gx, gy = cam.to_screen(196, MAIN_TOP)
    paste_sprite(layer, g_spr, k, gx, gy, flip=False)
    aura(img, layer, lt, 0.8)
    if RISE_AT <= lt < RISE_AT + 0.2:
        white(img, 0.3 * (1 - (lt - RISE_AT) / 0.2))


# ---------- the scene ----------

def draw(t: float, img: Image.Image) -> None:
    if t < T_CLOSE:
        _orb_shot(img, t)
    elif t < T_GATHER:
        lt = t - T_CLOSE
        close_up(img, lt, "casper", lerp(4.2, 4.6, phase(lt, 0, 0.8)), W / 2, 40, eyes=1 - phase(lt, 0.35, 0.8),
                 bg=lambda im, l: _mms_red(im, l, 240, 120, 1.6))
        white(img, 1 - phase(lt, 0, 0.15))
    elif t < T_FINALE:
        _gather(img, t - T_GATHER)
    elif t < T_MICHAEL:
        _finale(img, t - T_FINALE)
    elif t < T_HANDS:
        lt = t - T_MICHAEL
        p = ease_out(phase(lt, 0, 0.6))
        close_up(img, lt, "michael", lerp(3.2, 4.3, p), lerp(700, W / 2, p), lerp(700, 30, p),
                 angle=lerp(-12, 0, p) if p < 1 else 0)
    elif t < T_GITTE:
        _hands(img, t - T_HANDS)
    elif t < T_PYRAMID:
        lt = t - T_GITTE
        close_up(img, lt, "gitte", lerp(4.4, 5.0, ease_in_out(phase(lt, 0, 0.93))), W / 2, 0,
                 eyes=1 - phase(lt, 0.25, 0.6))
    else:
        _pyramid_shot(img, t - T_PYRAMID)
