"""Scene 8 (0:48.87-0:65.7): NEWCOMER Stig (the Pit reveal) - and Michael's charge into white.

1. red sky: the light from scene 7 is Stig's angel form (rings of eyes, flames) gliding down
2. a white flash: Stig himself, close, praying, his halo glowing
3. the name card (bottom band), still praying
4. Mads charges at the camera
5. Stig draws his cross like a sword, light glinting
6. Stig vs Mads (capture stig_mads, red-graded)
7. Michael raises his little sun, which grows and grows (Samus's charge shot)
8. Mads, then Stig, look round (portraits); the sun fires; white
"""
import math
from functools import lru_cache

from PIL import Image

from common import (ASSETS, MAIN_TOP, StageCam, W, H, anim, aura, background, ease_in_out, ease_out, footage,
                    glow_dot, lerp, move_frame, name_card, paste_sprite, phase, portrait, scaled, sprite_frame,
                    white)
from scene_05_final_smash import red_sky

START, END = 48.87, 65.7

# shot starts (reference cuts at 50.44, 51.44, 52.77, 54.57, 56.67, 58.84, 61.27, 61.77, 62.27)
T_CLOSE, T_CARD, T_DASH, T_DRAW, T_PLAY, T_SUN, T_FACES, T_FIRE, T_WHITE = (
    1.57, 2.57, 3.9, 5.7, 7.8, 11.97, 14.4, 15.4, 15.95)


@lru_cache(maxsize=None)
def _angel(i: int) -> Image.Image:
    sheet = Image.open(ASSETS / "fighters/slot_07/angel.png").convert("RGBA")
    return sheet.crop((i * 128, 0, (i + 1) * 128, 128))


def _red_clouds(img: Image.Image, lt: float, x0: int = 1500) -> None:
    bg = background("mms", int(W * 2.6), int(H * 2.6))
    y = int(lerp(50, 110, lt / 4))
    img.paste(bg.crop((x0, y, x0 + W, y + H)))
    red_sky(img)


def _descend(img: Image.Image, lt: float) -> None:
    _red_clouds(img, lt + 1)
    p = ease_out(phase(lt, 0, T_CLOSE))
    k = round(lerp(2, 5, p))
    a = _angel(int(lt * 15) % 8)
    s = scaled(a, k)
    cx, cy = lerp(W * 0.55, W * 0.5, p), lerp(H * 0.38, H * 0.5, p)
    glow_dot(img, cx, cy, s.width * 0.3, (255, 240, 200), 0.6)
    img.alpha_composite(s, (int(cx - s.width / 2), int(cy - s.height / 2)))
    white(img, phase(lt, T_CLOSE - 0.12, T_CLOSE))


def _pray(img: Image.Image, lt: float, k: int = 16, card: float = 0.0) -> None:
    _red_clouds(img, lt + 2.6, 1300)
    frames = anim("stig", "pray", 3)
    spr = frames[min(2, int(lt * 6))] if lt < 0.5 else frames[1 + int(lt * 2.5) % 2]
    x, bottom = W * 0.55, H + 60
    s = scaled(spr, k)
    # the halo: a soft gold glow behind his head
    glow_dot(img, x, bottom - s.height + 6 * k, 9 * k, (255, 230, 150), 0.7 + 0.15 * math.sin(lt * 5))
    layer = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    paste_sprite(layer, spr, k, x, bottom)
    aura(img, layer, lt, 0.35)
    white(img, 1 - phase(lt, 0, 0.2) if card == 0 else 0)
    name_card(img, "Stig", card, top=False)


def _dash(img: Image.Image, lt: float) -> None:
    # Mads runs along the deck, then leaps straight at the camera
    cam = StageCam("mms", 250, 165, 2.2)
    cam.back(img)
    red_sky(img)
    if lt < 0.65:
        x = lerp(170, 250, lt / 0.65)
        cam.fighter(img, sprite_frame("mads", "run", lt, 14), x, MAIN_TOP, 1)
        cam.front(img)
    else:
        cam.front(img)
        q = ease_in_out(phase(lt, 0.65, T_DRAW - T_DASH))
        k = round(lerp(cam.k, 40, q))
        spr = move_frame("mads", "forward_air", (lt - 0.65) * 0.8)
        paste_sprite(img, spr, k, lerp(cam.to_screen(250, 0)[0], W * 0.45, q), lerp(cam.to_screen(0, MAIN_TOP)[1], H + k * 20, q))


def _draw_cross(img: Image.Image, lt: float) -> None:
    _red_clouds(img, lt + 3, 1100)
    spr = move_frame("stig", "side_tilt", max(0.0, lt - 0.35), slow=2.5)
    layer = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    paste_sprite(layer, spr, 15, W * 0.42, H + 150)
    aura(img, layer, lt, 0.3)
    # a glint running along the cross as it comes round
    for at, x, y in ((0.55, 0.62, 0.42), (1.2, 0.7, 0.55), (1.7, 0.35, 0.3)):
        glow_dot(img, W * x, H * y, 60, (255, 255, 235), 1 - abs(lt - at) / 0.15 if abs(lt - at) < 0.15 else 0)


def _sun(img: Image.Image, lt: float) -> None:
    cam = StageCam("lindevej", 240, 160, 3.2)
    cam.back(img)
    red_sky(img)
    spr = sprite_frame("michael", "up_special", 0) if lt < 0.15 else anim("michael", "up_special", 3)[1]
    sx, sy = cam.to_screen(230, MAIN_TOP)
    paste_sprite(img, spr, cam.k, sx, sy)
    g = ease_in_out(phase(lt, 0.15, T_FACES - T_SUN))
    r = lerp(30, 260, g) * (1 + 0.04 * math.sin(lt * 30))
    cy = sy - cam.k * 52 - r * 0.6
    glow_dot(img, sx, cy, r * 1.4, (255, 140, 40), 0.7)
    glow_dot(img, sx, cy, r, (255, 220, 120), 1.0)
    glow_dot(img, sx, cy, r * 0.5, (255, 255, 240), 1.0)
    # motes drawn in
    for i in range(14):
        a = i * 2.39
        q = (lt * 1.3 + i * 0.17) % 1
        d = (r * 3) * (1 - q)
        glow_dot(img, sx + d * math.cos(a), cy + d * math.sin(a), 8 + 6 * q, (255, 220, 160), 0.8)


def _faces(img: Image.Image, lt: float) -> None:
    char = "mads" if lt < 0.5 else "stig"
    img.paste((40, 6, 10, 255), (0, 0, W, H))
    _red_clouds(img, lt + 5)
    p = portrait(char)
    z = 6.2
    pim = p.resize((int(p.width * z), int(p.height * z)), Image.NEAREST)
    img.alpha_composite(pim, (int(W / 2 - pim.width / 2 + (60 if char == "mads" else -60)), int(-pim.height * 0.12)))


def _fire(img: Image.Image, lt: float) -> None:
    cam = StageCam("lindevej", 250, 160, 2.2)
    cam.back(img)
    red_sky(img)
    sx, sy = cam.to_screen(160, MAIN_TOP)
    paste_sprite(img, anim("michael", "up_special", 3)[1], cam.k, sx, sy)
    # the sun leaves his hands and fills the frame
    q = ease_in_out(phase(lt, 0.0, T_WHITE - T_FIRE + 0.2))
    x = lerp(sx, W * 1.1, q)
    r = lerp(150, 900, q)
    glow_dot(img, x, sy - 300, r * 1.3, (255, 150, 50), 0.8)
    glow_dot(img, x, sy - 300, r, (255, 235, 150), 1.0)
    glow_dot(img, x, sy - 300, r * 0.6, (255, 255, 245), 1.0)


def draw(t: float, img: Image.Image) -> None:
    if t < T_CLOSE:
        _descend(img, t)
    elif t < T_CARD:
        _pray(img, t - T_CLOSE)
    elif t < T_DASH:
        _pray(img, t - T_CLOSE, 16, card=phase(t, T_CARD, T_CARD + 0.08))
    elif t < T_DRAW:
        _dash(img, t - T_DASH)
    elif t < T_PLAY:
        _draw_cross(img, t - T_DRAW)
    elif t < T_SUN:
        lt = t - T_PLAY
        if lt < 2.1:
            footage(img, "stig_mads", FOOT_A, lt, (960, 450, 1.4), (980, 470, 1.6), dur=2.1)
        else:
            footage(img, "stig_mads", FOOT_B, lt - 2.1, (960, 470, 1.7), (960, 470, 1.9), dur=2.1)
        red_sky(img)
    elif t < T_FACES:
        _sun(img, t - T_SUN)
    elif t < T_FIRE:
        _faces(img, t - T_FACES)
    else:
        _fire(img, t - T_FIRE)
        white(img, phase(t, T_WHITE - 0.25, T_WHITE + 0.1))


# capture windows (seconds in stig_mads), picked from its contact sheet
FOOT_A, FOOT_B = 12.0, 15.9
