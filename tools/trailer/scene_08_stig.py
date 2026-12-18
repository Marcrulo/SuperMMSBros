"""Scene 8 (0:48.87-0:65.7): NEWCOMER Stig (the Pit reveal) - and Michael's charge into white.

1. red sky: the light from scene 7 is Stig's angel form (rings of eyes, flames) gliding down
2. a white flash: Stig himself, close, praying, his halo glowing, loosing orbs of holy light (Pit's arrows)
3. the name card (bottom band), still praying and shooting
4. Mads charges along the deck; an orb of light skims at him, he leaps over it at the camera
5. Stig draws his cross like a sword, light glinting
6. Stig vs Mads (capture stig_mads, red-graded)
7. Michael raises his little sun, which grows and grows (Samus's charge shot)
8. Mads, then Stig, look round (portraits); the sun fires; white
"""
import math
from functools import lru_cache

from PIL import Image, ImageDraw

from common import (ASSETS, MAIN_TOP, StageCam, W, H, anim, aura, background, ease_in_out, ease_out, footage,
                    glow_dot, lerp, move_frame, name_card, paste_sprite, phase, portrait, scaled, sprite_frame,
                    white)
from scene_05_final_smash import red_sky

START, END = 48.87, 65.7

# shot starts (reference cuts at 50.44, 51.44, 52.77, 54.57, 56.67, 58.84, 61.27, 61.77, 62.27)
T_CLOSE, T_CARD, T_DASH, T_DRAW, T_PLAY, T_SUN, T_FACES, T_FIRE, T_WHITE = (
    1.57, 2.57, 3.9, 5.7, 7.8, 11.97, 14.4, 15.4, 15.95)
CARD_END = 3.7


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


SHOTS = (0.35, 0.95, 1.5, 2.05)     # pray-shot seconds an orb is loosed (the card is up from 1.0)


def _light_orb(img: Image.Image, x: float, y: float, r: float, lt: float, amount: float) -> None:
    """Stig's holy fire: a white core in layered pale-gold glow with a turning four-point glint."""
    glow_dot(img, x, y, r * 1.6, (255, 210, 120), 0.6 * amount)
    glow_dot(img, x, y, r, (255, 240, 190), amount)
    glow_dot(img, x, y, r * 0.45, (255, 255, 255), amount)
    d = ImageDraw.Draw(img)
    a = lt * 4
    for i in range(4):
        ang = a + i * math.pi / 2
        l = r * (1.5 if i % 2 else 1.1)
        d.line([x, y, x + l * math.cos(ang), y + l * math.sin(ang)], fill=(255, 255, 240, int(220 * amount)), width=5)



def light_burst(img: Image.Image, x: float, y: float, f: float) -> None:
    """An orb going off (f 0..1): a white flash, rays, an expanding ring of light."""
    if not 0 <= f < 1:
        return
    a = 1 - f
    glow_dot(img, x, y, 120 + 380 * f, (255, 235, 170), a)
    glow_dot(img, x, y, 60 + 120 * f, (255, 255, 255), a)
    d = ImageDraw.Draw(img)
    r = 80 + 520 * f
    d.ellipse([x - r, y - r * 0.35, x + r, y + r * 0.35], outline=(255, 245, 210, int(255 * a)), width=8)
    for i in range(10):
        ang = i * math.pi / 5 + 0.3
        d.line([x + 60 * math.cos(ang), y + 60 * math.sin(ang), x + (150 + 450 * f) * math.cos(ang),
                y + (150 + 450 * f) * math.sin(ang)], fill=(255, 250, 225, int(200 * a)), width=5)


def _pray(img: Image.Image, lt: float, k: int = 16, card: float = 0.0) -> None:
    _red_clouds(img, lt + 2.6, 1300)
    frames = anim("stig", "pray", 3)
    spr = frames[min(2, int(lt * 6))] if lt < 0.5 else frames[1 + int(lt * 2.5) % 2]
    x, bottom = W * 0.68, H + 60
    s = scaled(spr, k)
    # the halo: a soft gold glow behind his head
    glow_dot(img, x, bottom - s.height + 6 * k, 9 * k, (255, 230, 150), 0.7 + 0.15 * math.sin(lt * 5))
    layer = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    paste_sprite(layer, spr, k, x, bottom, flip=True)
    aura(img, layer, lt, 0.35)
    # like Pit's arrows: orbs of holy light gather at his hands and streak off to the left
    hx, hy = x - 16 * k, bottom - 25 * k
    for at in SHOTS:
        if at - 0.25 <= lt < at:                                  # gathering
            g = phase(lt, at - 0.25, at)
            _light_orb(img, hx, hy, 30 + 70 * g, lt, 0.4 + 0.6 * g)
        elif at <= lt < at + 0.4:                                 # loosed
            q = phase(lt, at, at + 0.3)
            ox = lerp(hx, -300, q)
            d = ImageDraw.Draw(img)
            for j in range(12):                                   # a long streak of fading light behind it
                x0 = ox + j * 45
                if x0 > hx:
                    break
                d.line([x0, hy, x0 + 45, hy], fill=(255, 240, 190, int(230 * (1 - j / 12))), width=max(2, 22 - 2 * j))
            for j in range(1, 6):                                 # and loose motes
                glow_dot(img, ox + j * 90, hy + 22 * math.sin(j * 2.1 + lt * 20), 34 - 5 * j, (255, 235, 170), 0.7 - 0.12 * j)
            _light_orb(img, ox, hy, 110, lt, 1.0)
            glow_dot(img, hx, hy, 160, (255, 250, 220), 1 - phase(lt, at, at + 0.12))     # the release flash
    white(img, 1 - phase(lt, 0, 0.2) if card == 0 else 0)
    name_card(img, "Stig", card, top=False)


DASH_LEAP, DASH_ORB = 1.05, (0.8, 1.35)     # he leaps at 1.05; an orb skims the deck at him 0.8-1.35


def _dash(img: Image.Image, lt: float) -> None:
    # Mads runs along the deck; an orb of light comes skimming along it at him; he leaps over it,
    # straight at the camera, and it goes off behind him
    cam = StageCam("mms", 250, 165, 2.2)
    cam.back(img)
    red_sky(img)
    floor = cam.to_screen(0, MAIN_TOP)[1]
    o0, o1 = DASH_ORB
    orb_y = floor - 55
    hop = 0.4                                   # the jump over the orb, before he flies at the camera
    sx = cam.to_screen(255, 0)[0]
    if lt < DASH_LEAP:
        x = lerp(170, 255, lt / DASH_LEAP)
        cam.fighter(img, sprite_frame("mads", "run", lt, 14), x, MAIN_TOP, 1)
    elif lt < DASH_LEAP + hop:
        q = phase(lt, DASH_LEAP, DASH_LEAP + hop)
        y = floor - 330 * math.sin(q * math.pi / 2)
        paste_sprite(img, sprite_frame("mads", "jump", lt, 10), cam.k, sx, y)
    cam.front(img)
    if o0 <= lt < o1:                           # skimming along the deck, under him
        q = phase(lt, o0, o1)
        ox = lerp(W + 150, W * 0.1, q)
        for j in range(1, 8):
            glow_dot(img, ox + j * 70, orb_y, 60 - 6 * j, (255, 235, 170), 0.7 - 0.09 * j)
        _light_orb(img, ox, orb_y, 105, lt, 1.0)
    light_burst(img, W * 0.1, orb_y, phase(lt, o1, o1 + 0.4) if lt >= o1 else -1)
    if lt >= DASH_LEAP + hop:                   # then straight at the camera
        q = ease_in_out(phase(lt, DASH_LEAP + hop, T_DRAW - T_DASH))
        k = round(lerp(cam.k, 40, q))
        spr = move_frame("mads", "forward_air", (lt - DASH_LEAP - hop) * 0.8)
        paste_sprite(img, spr, k, lerp(sx, W * 0.45, q), lerp(floor - 330, H + k * 20, q))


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
        frozen = t < CARD_END            # the frame freezes under the card, then moves on just before the cut
        _pray(img, (T_CARD if frozen else t) - T_CLOSE, 16, card=phase(t, T_CARD, T_CARD + 0.08) if frozen else 0)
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
