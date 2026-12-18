"""Scene 10 (0:75.37-0:83.87): NEWCOMER Pia (the Wario reveal) - she rides in on her cargo bike.

1. a wide, empty landscape (the castle stage's backdrop): a tiny rider far off, a dust trail
2-3. close-ups: the pedals turning, then the front wheel and box
4. Pia pedalling hard, side on, the world streaming past
5. her portrait with the name card (bottom band)
6. a grin, then the bike pops a wheelie and jumps
7. Stig and Sjippepigen stand waiting... the bike crashes into them; everyone flies; dust
"""
import math

from PIL import Image, ImageDraw

from common import (BIKE_REAR, MAIN_TOP, StageCam, W, H, anim, background, bike, ease_in_out, ease_out, lerp,
                    name_card, paste_sprite, phase, portrait, scaled, sprite_frame, white)
from scene_09_sjippepigen import smoke

START, END = 75.37, 83.87

# shot starts (reference cuts at 76.4, 77.2, 78.04, 79.37, 80.87, 81.2, 81.64, 82.54)
T_PEDALS, T_WHEEL, T_RIDE, T_CARD, T_GRIN, T_PIPE, T_JUMP, T_CRASH = 1.03, 1.83, 2.67, 4.0, 5.5, 5.83, 6.27, 7.17


def rider(spin: float, frame: int = 0) -> Image.Image:
    """Pia on her bike (bike pixels), facing right."""
    b = bike(spin)
    im = Image.new("RGBA", (b.width + 10, b.height + 30), (0, 0, 0, 0))
    im.alpha_composite(b, (0, 30))
    p = anim("pia", "crouch")[frame % 2]
    im.alpha_composite(p, (26 - p.width // 2, 30 + 33 - p.height - (1 if frame % 2 else 0)))
    return im


ROAD = 170          # height of the dirt road along the bottom (screen px, at zoom 1.5)


def _landscape(img: Image.Image, x: float, zoom: float = 1.0, road: float = ROAD) -> None:
    """The castle backdrop, with a dirt road across the bottom (so nobody rides on the lake)."""
    bg = background("slot_sunset", int(W * zoom), int(H * zoom))
    x = int(max(0, min(bg.width - W, x)))
    img.paste(bg.crop((x, bg.height - H, x + W, bg.height)))
    if road:
        d = ImageDraw.Draw(img)
        top = H - road
        d.rectangle([0, top, W, H], fill=(150, 112, 70, 255))
        d.rectangle([0, top, W, top + 10], fill=(96, 120, 52, 255))       # a grass verge
        for i in range(14):                                               # ruts streaming past
            rx = (i * 263 - x * 2.2) % (W + 300) - 150
            ry = top + 30 + (i * 53) % int(road - 40)
            d.rectangle([rx, ry, rx + 120, ry + 6], fill=(124, 90, 54, 255))


def _far(img: Image.Image, lt: float) -> None:
    _landscape(img, lerp(0, 120, lt), 1.15, road=60)
    k = 2
    r = scaled(rider(lt * 20, int(lt * 8)), k)
    x, y = lerp(W * 0.3, W * 0.42, lt / T_PEDALS), H - 25
    img.alpha_composite(r, (int(x - r.width / 2), int(y - r.height)))
    smoke(img, lt * 4, 0.25, (210, 180, 130))


def _pedals(img: Image.Image, lt: float) -> None:
    _landscape(img, 300 + 900 * lt, 1.6)
    k = 34
    r = scaled(rider(lt * 22, int(lt * 8)), k)
    # frame on the crank and Pia's feet
    img.alpha_composite(r, (int(W / 2 - 28 * k), int(H / 2 - 58 * k)))


def _wheel(img: Image.Image, lt: float) -> None:
    _landscape(img, 900 + 900 * lt, 1.6)
    k = 30
    r = scaled(rider(lt * 22, 0), k)
    img.alpha_composite(r, (int(W / 2 - 62 * k + 200 * lt), int(H / 2 - 58 * k)))
    smoke(img, lt * 6, 0.35, (210, 180, 130))


def _ride(img: Image.Image, lt: float) -> None:
    _landscape(img, 1700 * lt % 900, 1.5)
    k = 13
    r = scaled(rider(lt * 25, int(lt * 10)), k)
    bob = 6 * math.sin(lt * 40)
    x = lerp(W * 0.35, W * 0.55, ease_out(phase(lt, 0, T_CARD - T_RIDE)))
    img.alpha_composite(r, (int(x - r.width / 2), int(H - 60 - r.height + bob)))
    smoke(img, lt * 8, 0.3, (210, 180, 130))


def _card(img: Image.Image, lt: float, card: float) -> None:
    _landscape(img, 600 + 400 * lt, 1.5)
    p = portrait("pia")
    z = 5.0 + 0.2 * lt
    pim = p.resize((int(p.width * z), int(p.height * z)), Image.NEAREST)
    img.alpha_composite(pim, (int(W * 0.6 - pim.width / 2), int(H - pim.height * 0.88)))
    name_card(img, "Pia", card, top=False)


def _grin(img: Image.Image, lt: float) -> None:
    _landscape(img, 900, 1.5)
    p = portrait("pia")
    z = 7.5
    pim = p.resize((int(p.width * z), int(p.height * z)), Image.NEAREST)
    img.alpha_composite(pim, (int(W * 0.5 - pim.width / 2), int(-pim.height * 0.22)))


def _jump(img: Image.Image, lt: float, start: float) -> None:
    _landscape(img, 500 + 600 * lt, 1.4)
    k = 12
    r = scaled(rider(lt * 25, 0), k)
    q = phase(lt, start, start + 0.9)
    ang = 18 * math.sin(min(1.0, (lt - start + 0.4) / 0.9) * math.pi) if lt > start - 0.4 else 0
    r = r.rotate(ang, Image.NEAREST, expand=True, center=(BIKE_REAR[0] * k, (BIKE_REAR[1] + 30) * k))
    x = lerp(W * 0.25, W * 0.7, phase(lt, 0, T_CRASH - T_PIPE))
    y = H - 60 - 380 * math.sin(q * math.pi)
    img.alpha_composite(r, (int(x - r.width / 2), int(y - r.height)))
    smoke(img, lt * 8, 0.25, (210, 180, 130))


def _crash(img: Image.Image, lt: float) -> None:
    cam = StageCam("slot_sunset", 240, 165, 2.6)
    cam.back(img)
    hit = 0.45
    k = cam.k
    # the two newcomers, waiting, then sent flying
    for char, x, facing, vx in (("stig", 228, 1, -150), ("sjippepigen", 262, -1, 170)):
        if lt < hit:
            cam.fighter(img, sprite_frame(char, "idle", lt, 6), x, MAIN_TOP, facing)
        else:
            q = lt - hit
            cam.fighter(img, sprite_frame(char, "hurt", q, 12), x + vx * q, MAIN_TOP - 260 * q + 200 * q * q, facing)
    # the bike flies in from the right, front first, and tumbles
    q = phase(lt, 0, hit)
    bx = lerp(W + 300, cam.to_screen(246, 0)[0], q)
    by = lerp(H * 0.35, cam.to_screen(0, MAIN_TOP)[1], q)
    spin_ang = 0 if lt < hit else (lt - hit) * 900
    r = scaled(rider(lt * 25, 0), k).transpose(Image.FLIP_LEFT_RIGHT).rotate(spin_ang, Image.NEAREST, expand=True)
    if lt >= hit:
        bx += 300 * (lt - hit)
        by -= 500 * (lt - hit) - 700 * (lt - hit) ** 2
    img.alpha_composite(r, (int(bx - r.width / 2), int(by - r.height)))
    cam.front(img)
    if lt >= hit:
        smoke(img, lt * 5, min(0.6, (lt - hit) * 2), (205, 180, 140))
        white(img, 0.5 * (1 - phase(lt, hit, hit + 0.1)))


def draw(t: float, img: Image.Image) -> None:
    if t < T_PEDALS:
        _far(img, t)
    elif t < T_WHEEL:
        _pedals(img, t - T_PEDALS)
    elif t < T_RIDE:
        _wheel(img, t - T_WHEEL)
    elif t < T_CARD:
        _ride(img, t - T_RIDE)
    elif t < T_GRIN:
        _card(img, 0.0, phase(t, T_CARD, T_CARD + 0.08))        # a frozen frame under the card
    elif t < T_PIPE:
        _grin(img, t - T_GRIN)
    elif t < T_CRASH:
        _jump(img, t - T_PIPE, T_JUMP - T_PIPE)
    else:
        _crash(img, t - T_CRASH)
