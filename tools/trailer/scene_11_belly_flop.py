"""Scene 11 (0:83.87-0:94.04): Pia's close-up comedy and the belly flop (Wario's fart).

1. everyone dusts themselves off and stares (two group shots)
2. Pia close: looks one way, the other, then grins (her bike wrecked and smoking behind)
3-4. her belly, then closer: it swells up like Wario's before his fart
5. the group, worried
6. she leaps up out of frame... and comes down belly first: a blinding flash
7. a wall of shocked faces; the glare dies over the horizon
"""
import math

import numpy as np

from PIL import Image, ImageChops, ImageFilter

from common import (MAIN_TOP, StageCam, W, H, add_light, anim, background, glow_dot, lerp, move_frame,
                    paste_sprite, phase, portrait, scaled, sprite_frame, white, ease_out)
from scene_09_sjippepigen import smoke
from common import bike, ease_in_out

START, END = 83.87, 94.04

# shot starts (reference cuts at 84.87, 88.87, 90.37, 91.27, 91.77, 94.04; flash 92.9, faces 93.4, horizon 93.9)
T_WIDE, T_PIA, T_BELLY, T_BUTTON, T_WORRY, T_FLOP, T_FLASH, T_FACES, T_HORIZON = (
    0.5, 1.0, 5.0, 6.5, 7.4, 7.9, 9.0, 9.5, 9.95)

GROUP = [("sjippepigen", 1), ("stig", 1), ("mads", 1), ("casper", 1), ("michael", -1), ("nina", -1), ("gitte", -1)]


def _group(img: Image.Image, lt: float, wide: bool, worried: bool = False) -> None:
    cam = StageCam("slot_sunset", 250, 160, 2.3 if wide else 3.4)
    cam.back(img)
    chars = GROUP if wide else GROUP[:2]
    x0 = 250 - (len(chars) - 1) * 13 if wide else 236
    for i, (char, facing) in enumerate(chars):
        x = x0 + i * (26 if wide else 30)
        name = "shield" if worried and i % 2 else "idle"
        cam.fighter(img, sprite_frame(char, name, lt + i * 0.3, 6), x, MAIN_TOP, facing)
    cam.front(img)
    smoke(img, lt + 3, 0.2, (205, 180, 140))


def _pia(img: Image.Image, lt: float) -> None:
    bg = background("slot_sunset", int(W * 1.4), int(H * 1.4))
    img.paste(bg.crop((500, bg.height - H, 500 + W, bg.height)))
    # the wrecked bike behind her, on its side, smoking
    wreck = scaled(bike(0.0), 9).rotate(-100, Image.NEAREST, expand=True)
    img.alpha_composite(wreck, (1250, 300))
    smoke(img, lt * 2, 0.45, (70, 66, 64))
    p = portrait("pia")
    # looks one way, the other, then back and leans in with a grin
    flip = 1.0 < lt < 1.6 or 2.3 < lt < 2.8
    look = (-40 if flip else 40) * (lt < 3.0)
    z = 6.2 + 0.6 * ease_out(phase(lt, 3.0, 3.6))
    pim = p.resize((int(p.width * z), int(p.height * z)), Image.NEAREST)
    if flip:
        pim = pim.transpose(Image.FLIP_LEFT_RIGHT)
    img.alpha_composite(pim, (int(W / 2 - pim.width / 2 + look), int(H - pim.height * 0.92 + 8 * math.sin(lt * 6))))


BELLY = (12.5, 28.0, 12.0)   # her belly's centre and the reach of the swelling, in sprite pixels (idle drawing)
SUB = 6                       # the swelling is warped at 6x, then scaled up the rest of the way


def inflate(spr: Image.Image, g: float, centre: tuple[float, float] | None = None) -> Image.Image:
    """Pia's belly swelling like Wario's before his fart: magnify round her belly (g = 0 none ... ~1.5 huge)."""
    bx, by = centre or BELLY[:2]
    pad = int(BELLY[2])
    big = scaled(spr, SUB)
    canvas = Image.new("RGBA", (big.width + 2 * pad * SUB, big.height + 2 * pad * SUB), (0, 0, 0, 0))
    canvas.alpha_composite(big, (pad * SUB, pad * SUB))
    if g <= 0:
        return canvas
    a = np.asarray(canvas)
    hgt, wid = a.shape[:2]
    cx, cy, r = (bx + pad) * SUB, (by + pad) * SUB, BELLY[2] * SUB * (1 + 0.5 * g)
    ys, xs = np.mgrid[0:hgt, 0:wid].astype(np.float32)
    dx, dy = xs - cx, ys - cy
    d = np.sqrt(dx * dx + dy * dy) + 1e-6
    f = np.where(d < r, (d / r) ** g, 1.0)                    # < 1 inside: samples nearer the centre = swollen
    sx = np.clip(cx + dx * f, 0, wid - 1).astype(np.int32)
    sy = np.clip(cy + dy * f, 0, hgt - 1).astype(np.int32)
    return Image.fromarray(a[sy, sx], "RGBA")


def _belly(img: Image.Image, lt: float, k: int, y_mid: float, g: float = 0.0) -> None:
    bg = background("slot_sunset", int(W * 1.4), int(H * 1.4))
    img.paste(bg.crop((500, bg.height - H, 500 + W, bg.height)))
    spr = sprite_frame("pia", "idle", 0, 5)                 # stands still, holding her breath
    s = inflate(spr, g)
    s = s.resize((s.width * k // SUB, s.height * k // SUB), Image.NEAREST)
    # centre the frame on her belly (about 60 % down the drawing)
    img.alpha_composite(s, (int(W / 2 - s.width / 2), int(H / 2 - s.height * y_mid)))


def _flop(img: Image.Image, lt: float) -> None:
    cam = StageCam("slot_sunset", 250, 150, 2.6)
    cam.back(img)
    flop_at = T_FLASH - T_FLOP
    sx, floor = cam.to_screen(250, MAIN_TOP)
    if lt < 0.45:                                   # crouch and leap up out of the top
        spr = sprite_frame("pia", "crouch" if lt < 0.15 else "jump", lt, 8)
        y = floor - max(0.0, lt - 0.15) ** 2 * 14000
        fat = inflate(spr, 1.3, (spr.width * 0.43, spr.height * 0.62))      # still holding her breath
        fat = fat.resize((fat.width // SUB, fat.height // SUB), Image.NEAREST)
        paste_sprite(img, fat, cam.k, sx, y + BELLY[2] * cam.k)
    elif lt < flop_at:                              # dropping back down, belly first
        q = phase(lt, 0.75, flop_at)
        spr = anim("pia", "down_special_dive", 1)[0]
        paste_sprite(img, spr, cam.k, sx, lerp(-300, floor, q * q))
    else:
        paste_sprite(img, move_frame("pia", "down_special", lt - flop_at), cam.k, sx, floor)
    cam.front(img)
    if lt >= flop_at - 0.05:
        f = phase(lt, flop_at - 0.05, flop_at + 0.25)
        glow_dot(img, sx, floor - 40, 200 + 1600 * f, (255, 235, 170), 1.0)
        white(img, f)


# the reference's wall of faces is cut unevenly: slanted dividers, a zigzag across the middle, black gaps
FACE_TOP = ["sjippepigen", "stig", "mads", "kim", "henrik"]
FACE_BOTTOM = ["gitte", "casper", "michael", "nina", "magnus"]
MID = [(0, 560), (420, 470), (820, 610), (1260, 420), (1640, 560), (1920, 470)]   # the zigzag
TOP_CUTS = [(-40, -40), (390, 330), (760, 860), (1150, 1240), (1560, 1500), (1960, 1960)]   # x at top, x at the zigzag
BOTTOM_CUTS = [(-40, -40), (300, 370), (820, 700), (1310, 1400), (1620, 1560), (1960, 1960)]  # x at the zigzag, x at bottom
TILTS = [-8, 5, -4, 7, -6, 6, -5, 3, -7, 4]


def _wall_masks() -> list[Image.Image]:
    from PIL import ImageDraw as D
    above = Image.new("L", (W, H), 0)
    D.Draw(above).polygon([(0, 0), (W, 0)] + list(reversed(MID)), fill=255)
    below = Image.eval(above, lambda v: 255 - v)
    masks = []
    for cuts, half, top in ((TOP_CUTS, above, True), (BOTTOM_CUTS, below, False)):
        for i in range(5):
            (a0, a1), (b0, b1) = cuts[i], cuts[i + 1]
            y0, y1 = (-10, H * 0.75) if top else (H * 0.3, H + 10)
            m = Image.new("L", (W, H), 0)
            D.Draw(m).polygon([(a0, y0), (b0, y0), (b1, y1), (a1, y1)], fill=255)
            masks.append(ImageChops.multiply(m, half))
    return masks


def _faces(img: Image.Image, lt: float) -> None:
    """A wall of shocked faces in the glare, in uneven slanted panels."""
    img.paste((0, 0, 0, 255), (0, 0, W, H))
    masks = _wall_masks()
    for i, (c, m) in enumerate(zip(FACE_TOP + FACE_BOTTOM, masks)):
        x0, y0, x1, y1 = m.getbbox()
        p = portrait(c).rotate(TILTS[i], Image.BICUBIC, expand=True)
        z = max((x1 - x0) / p.width, (y1 - y0) / p.height) * (1.1 + 0.03 * lt)
        pim = p.resize((int(p.width * z), int(p.height * z)), Image.NEAREST)
        layer = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        layer.alpha_composite(pim, (int((x0 + x1) / 2 - pim.width / 2), int((y0 + y1) / 2 - pim.height * 0.45)))
        layer.putalpha(ImageChops.multiply(layer.getchannel("A"), m.filter(ImageFilter.MinFilter(13))))
        img.alpha_composite(layer)
    glare = Image.new("RGBA", (W, H), (255, 220, 160, int(170 * (1 - phase(lt, 0, 0.45)))))
    add_light(img, glare)


def _horizon(img: Image.Image, lt: float) -> None:
    img.paste((30, 24, 40, 255), (0, 0, W, H))
    glow_dot(img, W / 2, H * 0.72, 700, (255, 200, 120), 1.0)
    img.paste((20, 16, 22, 255), (0, int(H * 0.72), W, H))


def _swell(t: float) -> float:
    # she sucks in air across both belly shots, with a little wobble on each breath
    g = 1.4 * ease_in_out(phase(t, T_BELLY, T_WORRY - 0.2))
    return g * (1 + 0.06 * math.sin(t * 18))


def draw(t: float, img: Image.Image) -> None:
    if t < T_WIDE:
        _group(img, t, wide=False)
    elif t < T_PIA:
        _group(img, t, wide=True)
    elif t < T_BELLY:
        _pia(img, t - T_PIA)
    elif t < T_BUTTON:
        _belly(img, t - T_BELLY, 30, 0.62, _swell(t))
    elif t < T_WORRY:
        _belly(img, t - T_BUTTON, 48, 0.66, _swell(t))
    elif t < T_FLOP:
        _group(img, t, wide=True, worried=True)
    elif t < T_FACES:
        _flop(img, t - T_FLOP)
        if t >= T_FLASH:
            white(img, 1 - phase(t, T_FLASH + 0.2, T_FACES))
    elif t < T_HORIZON:
        _faces(img, t - T_FACES)
    else:
        _horizon(img, t - T_HORIZON)
