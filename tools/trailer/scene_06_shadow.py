"""Scene 6 (0:33.4-0:36.77): the threat. On a dark MMS the veterans scrap, tiny; the camera tilts up
and a giant shadow of Mads rises behind the stage, his glasses glinting. Then a low angle on the
veterans staring up at him, Michael raising a giant hand.

Ends at the reference's cut to the red sky (36.77), where scene 7 (Mads's reveal) begins."""
import math
from functools import lru_cache

from PIL import Image, ImageDraw, ImageFilter

from common import (MAIN_TOP, StageCam, W, H, add_light, anim, clamp, ease_in_out, ease_out, glow_dot, lerp,
                    move_frame, paste_sprite, phase, scaled, sprite_frame)

START, END = 33.4, 36.77
T_LOW = 2.0          # cut to the low angle (reference 35.4)

LENSES = ((20.5, 10.5), (26.5, 10.5))     # Mads's lens centres in his idle drawing 0


@lru_cache(maxsize=None)
def _shadow(k: int) -> Image.Image:
    """Mads's idle drawing as a near-black silhouette with a faint red rim, scaled k times."""
    spr = anim("mads", "idle")[0]
    a = spr.getchannel("A")
    r, g, b, _ = spr.split()     # very dark, but his shapes still faintly there
    body = Image.merge("RGBA", (r.point(lambda v: 8 + v * 0.13), g.point(lambda v: 6 + v * 0.09),
                                b.point(lambda v: 10 + v * 0.1), a))
    big = body.resize((spr.width * k, spr.height * k), Image.NEAREST)
    pad = 2 * k
    canvas = Image.new("RGBA", (big.width + 2 * pad, big.height + 2 * pad), (0, 0, 0, 0))
    canvas.alpha_composite(big, (pad, pad))
    big = canvas
    rim = big.getchannel("A").filter(ImageFilter.GaussianBlur(k * 0.7))
    edge = Image.new("RGBA", big.size, (230, 60, 30, 0))
    edge.putalpha(rim.point(lambda v: int(230 * math.sin(v / 255 * math.pi))))
    out = Image.new("RGBA", big.size, (0, 0, 0, 0))
    out.alpha_composite(edge)
    out.alpha_composite(big)
    return out


def darken(img: Image.Image, mul=(0.32, 0.26, 0.24), floor_glow: float = 0.0, floor_y: float = H) -> None:
    r, g, b, a = img.split()
    r, g, b = (c.point(lambda v, m=m: int(v * m)) for c, m in zip((r, g, b), mul))
    img.paste(Image.merge("RGBA", (r, g, b, a)))
    if floor_glow:
        light = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        d = ImageDraw.Draw(light)
        d.ellipse([W * 0.12, floor_y - 120, W * 0.88, floor_y + 160], fill=(255, 150, 60, int(110 * floor_glow)))
        add_light(img, light.filter(ImageFilter.GaussianBlur(60)))


def shadow_mads(img: Image.Image, k: int, cx: float, bottom: float, glint: float, clip_y: float = H) -> None:
    """The giant shadow, its feet at (cx, bottom), cut off below clip_y (behind the stage)."""
    s = _shadow(k)
    x0, y0 = int(cx - s.width / 2), int(bottom - s.height)
    if clip_y < bottom:
        s = s.crop((0, 0, s.width, max(1, int(clip_y - y0))))
    img.alpha_composite(s, (x0, y0))
    if glint > 0:
        x0, y0 = x0 + 2 * k, y0 + 2 * k        # the padding round the drawing
        d = ImageDraw.Draw(img)
        for lx, ly in LENSES:
            c = int(255 * clamp(glint))
            d.rectangle([x0 + (lx - 1) * k, y0 + (ly - 1) * k, x0 + (lx + 1) * k, y0 + (ly + 1) * k],
                        fill=(c, c, int(c * 0.92), 255))
            glow_dot(img, x0 + (lx + 0.3) * k, y0 + (ly + 0.3) * k, k * 1.6, (255, 250, 230), glint)


# the veterans scrapping on the dark stage: (char, x, facing, moves (name, at))
FIGHT = [
    ("casper", 204, 1, [("jab", 0.1), ("side_tilt", 0.7)]),
    ("michael", 236, -1, [("up_tilt", 0.4)]),
    ("nina", 268, 1, [("down_tilt", 0.2)]),
    ("gitte", 296, -1, [("side_tilt", 0.55), ("jab", 1.2)]),
]


def _wide(img: Image.Image, lt: float) -> None:
    up = ease_in_out(phase(lt, 0.5, 1.9))
    cam = StageCam("mms", 250, lerp(170, 120, up), lerp(1.7, 1.45, up))
    cam.back(img)
    darken(img)
    floor = cam.to_screen(0, MAIN_TOP)[1]
    # the shadow rises behind the stage
    rise = ease_out(phase(lt, 0.35, 1.7))
    k = 21
    cx = cam.to_screen(252, 0)[0]
    shadow_mads(img, k, cx, lerp(floor + _shadow(k).height + 40, floor + 0.36 * _shadow(k).height, rise),
                glint=phase(lt, 1.45, 1.6) - phase(lt, 1.75, 1.95), clip_y=floor)
    for char, x, facing, moves in FIGHT:
        spr = sprite_frame(char, "idle", lt + x * 0.01, 7.5)
        for name, at in moves:
            if at <= lt < at + 0.4:
                spr = move_frame(char, name, lt - at, slow=1.3)
        # they stop and look once the glasses glint
        cam.fighter(img, spr, x, MAIN_TOP, facing)
    cam.front(img)
    darken(img, (1.0, 1.0, 1.0), floor_glow=0.8, floor_y=floor)


def _low(img: Image.Image, lt: float) -> None:
    # low angle: the floor at the bottom, the veterans big at the left, the shadow towering at the right
    cam = StageCam("mms", 250, 120, 2.6 + 0.12 * lt)
    cam.back(img)
    darken(img, (0.38, 0.22, 0.22))
    floor = H - 40
    s_k = 40
    sh = _shadow(s_k).height
    shadow_mads(img, s_k, W * 0.56, sh - 2 * s_k + 20 + 40 * lt, glint=0.75 + 0.25 * math.sin(lt * 6))
    darken(img, (1.0, 1.0, 1.0), floor_glow=1.0, floor_y=floor)
    k = 10
    paste_sprite(img, sprite_frame("nina", "idle", lt, 6), k, 150, floor)
    paste_sprite(img, sprite_frame("casper", "idle", lt + 0.3, 6), k, 430, floor + 20)
    paste_sprite(img, sprite_frame("gitte", "idle", lt + 0.6, 6), k, 700, floor + 30)
    # Michael in front, facing the shadow, sending a giant hand up at it
    m_spr = move_frame("michael", "neutral_special", lt - 0.45) if lt > 0.45 else sprite_frame("michael", "idle", lt, 6)
    paste_sprite(img, m_spr, 14, 1560, H + 60, flip=True)
    if lt > 0.55:
        hand = Image.open(__import__("common").ASSETS / "fighters/slot_05/hand.png").convert("RGBA")
        hand = hand.crop((0, 0, hand.width // 2, hand.height))
        p = ease_out(phase(lt, 0.55, 0.85))
        h = scaled(hand, 10, flip=True).rotate(-35, Image.NEAREST, expand=True)
        img.alpha_composite(h, (int(lerp(1450, 1300, p) - h.width / 2), int(lerp(H, 420, p))))


def draw(t: float, img: Image.Image) -> None:
    if t < T_LOW:
        _wide(img, t)
    else:
        _low(img, t - T_LOW)
