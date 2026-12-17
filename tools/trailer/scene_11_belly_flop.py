"""Scene 11 (0:83.87-0:94.04): Pia's close-up comedy and the belly flop (Wario's fart).

1. everyone dusts themselves off and stares (two group shots)
2. Pia close: looks one way, the other, then grins (her bike wrecked and smoking behind)
3-4. her belly, then closer
5. the group, worried
6. she leaps up out of frame... and comes down belly first: a blinding flash
7. a wall of shocked faces; the glare dies over the horizon
"""
import math

from PIL import Image

from common import (MAIN_TOP, StageCam, W, H, add_light, anim, background, glow_dot, lerp, move_frame,
                    paste_sprite, phase, portrait, scaled, sprite_frame, white, ease_out)
from scene_09_sjippepigen import smoke
from common import bike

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


def _belly(img: Image.Image, lt: float, k: int, y_mid: float) -> None:
    bg = background("slot_sunset", int(W * 1.4), int(H * 1.4))
    img.paste(bg.crop((500, bg.height - H, 500 + W, bg.height)))
    spr = sprite_frame("pia", "idle", lt, 5)
    s = scaled(spr, k)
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
        paste_sprite(img, spr, cam.k, sx, y)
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


def _faces(img: Image.Image, lt: float) -> None:
    """A wall of shocked faces in the glare."""
    chars = ["mads", "sjippepigen", "stig", "casper", "michael", "nina", "gitte", "kim", "henrik", "magnus"]
    cols, rows = 5, 2
    cw, ch = W // cols, H // rows
    for i, c in enumerate(chars):
        p = portrait(c)
        z = max(cw / p.width, ch / p.height) * 1.05
        pim = p.resize((int(p.width * z), int(p.height * z)), Image.NEAREST)
        x, y = (i % cols) * cw, (i // cols) * ch
        img.alpha_composite(pim.crop((0, 0, cw, ch)), (x, y))
    glare = Image.new("RGBA", (W, H), (255, 220, 160, int(170 * (1 - phase(lt, 0, 0.45)))))
    add_light(img, glare)


def _horizon(img: Image.Image, lt: float) -> None:
    img.paste((30, 24, 40, 255), (0, 0, W, H))
    glow_dot(img, W / 2, H * 0.72, 700, (255, 200, 120), 1.0)
    img.paste((20, 16, 22, 255), (0, int(H * 0.72), W, H))


def draw(t: float, img: Image.Image) -> None:
    if t < T_WIDE:
        _group(img, t, wide=False)
    elif t < T_PIA:
        _group(img, t, wide=True)
    elif t < T_BELLY:
        _pia(img, t - T_PIA)
    elif t < T_BUTTON:
        _belly(img, t - T_BELLY, 30, 0.62)
    elif t < T_WORRY:
        _belly(img, t - T_BUTTON, 48, 0.66)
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
