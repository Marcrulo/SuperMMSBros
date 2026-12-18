"""Scene 9 (0:65.7-0:75.37): NEWCOMER Sjippepigen (the Zero Suit Samus reveal).

1. white from the sun's blast fades into smoke on a dim stage
2. a figure skips out of the smoke: the skipping-girl statue, come alive, her jump rope whirling
3. close, from low: she rises and skips, the rope going faster and faster
4. her portrait with the name card (bottom band)
5. face-off: Stig and Sjippepigen, close
6. a bicycle wheel rolls past right in front of the camera, kicking up dust (Pia is coming)
7. Stig and Sjippepigen turn to look
"""
import math
from functools import lru_cache

from PIL import Image, ImageChops, ImageDraw, ImageFilter

from common import (BIKE_FRONT, BIKE_R, MAIN_TOP, StageCam, W, H, anim, bike, ease_in_out, ease_out, glow_dot,
                    lerp, move_frame, name_card, paste_sprite, phase, portrait, scaled, sprite_frame, white)

START, END = 65.7, 75.37

# shot starts (reference cuts at 65.97, 68.17, 71.33, 72.67, 73.83, 74.7)
T_SMOKE, T_RISE, T_CARD, T_FACE, T_WHEEL, T_TURN = 0.27, 2.47, 5.63, 6.97, 8.13, 9.0


@lru_cache(maxsize=None)
def _smoke_tex() -> Image.Image:
    """A soft, tileable-ish grey cloud texture at quarter size."""
    n = Image.effect_noise((W // 16, H // 8), 110).resize((W // 2, H // 4), Image.BICUBIC)
    return n.filter(ImageFilter.GaussianBlur(10)).point(lambda v: max(0, min(255, (v - 90) * 2)))


def smoke(img: Image.Image, lt: float, amount: float, color=(150, 140, 135)) -> None:
    tex = _smoke_tex()
    for i, (speed, alpha) in enumerate(((40, 0.7), (-25, 0.55))):
        off = int(lt * speed) % tex.width
        layer = ImageChops.offset(tex, off, i * 30).crop((0, 0, W // 4, H // 4)).resize((W, H), Image.BILINEAR)
        cloud = Image.new("RGBA", (W, H), (*color, 0))
        cloud.putalpha(layer.point(lambda v: int(v * alpha * amount)))
        img.alpha_composite(cloud)


def _dim_stage(img: Image.Image, cx=240, cy=165, zoom=2.4) -> StageCam:
    cam = StageCam("cafe_slotsbio", cx, cy, zoom)
    cam.back(img)
    r, g, b, a = img.split()
    img.paste(Image.merge("RGBA", (r.point(lambda v: int(v * 0.45)), g.point(lambda v: int(v * 0.42)),
                                   b.point(lambda v: int(v * 0.45)), a)))
    return cam


# ---------- her jump rope (the game draws it in code, so it is drawn here too) ----------

HANDS = ((2.5, 31.0), (26.5, 31.0))      # back and front hand in her idle/run drawings (sprite px)
BODY = (14.0, 24.0)                      # the loop circles round here
PAD = 12


def with_rope(spr: Image.Image, k: int, turn: float) -> tuple[Image.Image, int]:
    """Her drawing at scale k with the skipping rope; `turn` is the rope's angle (0 = over her head,
    pi = under her feet). Returns the picture and the padding added round the drawing (screen px)."""
    pad = PAD * k
    im = Image.new("RGBA", (spr.width * k + 2 * pad, spr.height * k + 2 * pad), (0, 0, 0, 0))
    tip = (BODY[0] + 13 * math.sin(turn), BODY[1] - 29 * math.cos(turn))
    (ax, ay), (bx, by) = HANDS
    mx, my = (ax + bx) / 2, (ay + by) / 2
    pts = []
    for i in range(25):
        u = math.pi * i / 24
        f = (1 - math.cos(u)) / 2
        x = ax + (bx - ax) * f + (tip[0] - mx) * math.sin(u)
        y = ay + (by - ay) * f + (tip[1] - my) * math.sin(u)
        pts.append((pad + x * k, pad + y * k))
    rope = Image.new("RGBA", im.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(rope)
    d.line(pts, fill=(34, 26, 30, 255), width=int(k * 1.8), joint="curve")
    d.line(pts, fill=(200, 72, 56, 255), width=max(1, int(k * 0.9)), joint="curve")
    behind = math.cos(turn) > 0          # going over the top: behind her; coming under: in front
    if behind:
        im.alpha_composite(rope)
    im.alpha_composite(scaled(spr, k), (pad, pad))
    if not behind:
        im.alpha_composite(rope)
    return im, pad


def skipping(img: Image.Image, spr: Image.Image, k: int, cx: float, bottom: float, turn: float,
             shade: float = 1.0) -> None:
    """Paste her skipping: hops as the rope passes under her feet."""
    hop = 4 * k * max(0.0, -math.cos(turn)) ** 2
    im, pad = with_rope(spr, k, turn)
    if shade < 1:
        r, g, b, a = im.split()
        im = Image.merge("RGBA", tuple(c.point(lambda v: int(v * shade)) for c in (r, g, b)) + (a,))
    img.alpha_composite(im, (int(cx - im.width / 2), int(bottom - hop - spr.height * k - pad)))


def _walk(img: Image.Image, lt: float) -> None:
    cam = _dim_stage(img, 240, 150, 1.9)
    # the statue walks toward the camera: a slow walk, growing, dark at first
    p = phase(lt, 0, T_RISE - T_SMOKE)
    k = round(lerp(6, 9, p))
    spr = sprite_frame("sjippepigen", "run", lt, 6)
    sx, sy = cam.to_screen(240, MAIN_TOP)
    skipping(img, spr, k, sx, sy, lt * 2 * math.pi * 1.6, shade=0.25 + 0.4 * p)
    cam.front(img)
    smoke(img, lt, 1.0 - 0.35 * p)
    white(img, 1 - phase(lt, -T_SMOKE, 0.25))


def _rise(img: Image.Image, lt: float) -> None:
    cam = _dim_stage(img, 240, 150, 3.0)
    smoke(img, lt + 3, 0.5)
    x, bottom = W * 0.5, H - 70
    if lt < 0.5:
        spr = sprite_frame("sjippepigen", "crouch", lt, 6)
        paste_sprite(img, spr, 17, x - 80 * ease_out(phase(lt, 0, 1.4)), bottom + 120 * (1 - ease_out(phase(lt, 0, 0.8))))
    else:
        # up, and skipping: the rope whirls faster and faster
        spr = sprite_frame("sjippepigen", "idle", 0, 6)
        spin = 1.2 + 1.6 * phase(lt, 0.5, 2.5)
        skipping(img, spr, 16, x - 80 * ease_out(phase(lt, 0, 1.4)), bottom + 120 * (1 - ease_out(phase(lt, 0, 0.8))),
                 math.pi + (lt - 0.5) * 2 * math.pi * spin)
    smoke(img, lt + 7, 0.25)


def _card(img: Image.Image, lt: float, card: float) -> None:
    _dim_stage(img, 250, 140, 2.0)
    smoke(img, lt + 9, 0.35)
    p = portrait("sjippepigen")
    z = 4.6 + 0.2 * lt
    pim = p.resize((int(p.width * z), int(p.height * z)), Image.NEAREST)
    img.alpha_composite(pim, (int(W * 0.58 - pim.width / 2), int(H - pim.height * 0.9)))
    name_card(img, "Sjippepigen", card, top=False)


def _faceoff(img: Image.Image, lt: float, turn: bool = False) -> None:
    _dim_stage(img, 240, 150, 3.2 + 0.1 * lt)
    smoke(img, lt + 11, 0.3)
    k = 14
    stig = sprite_frame("stig", "idle", lt, 6)
    sj = sprite_frame("sjippepigen", "idle", lt + 0.2, 6)
    paste_sprite(img, stig, k, W * 0.27, H + 30)
    paste_sprite(img, sj, k, W * 0.72, H + 30, flip=not turn)


def _wheel(img: Image.Image, lt: float) -> None:
    _dim_stage(img, 240, 175, 3.6)
    # the bike rolls past from right to left, right in front of the camera: we see the front wheel and box
    k = 42
    spin = -lt * 14
    b = scaled_bike(spin, k)
    x = lerp(W * 0.6, -W * 0.2, phase(lt, 0, T_TURN - T_WHEEL)) - (b.width - BIKE_FRONT[0] * k)
    y = H + 40 - (BIKE_FRONT[1] + BIKE_R) * k
    img.alpha_composite(b, (int(x), int(y)))
    smoke(img, lt * 3, 0.6, (190, 160, 120))     # dust


def scaled_bike(spin: float, k: int) -> Image.Image:
    return bike(spin).transpose(Image.FLIP_LEFT_RIGHT).resize((bike(0).width * k, bike(0).height * k), Image.NEAREST)


def draw(t: float, img: Image.Image) -> None:
    if t < T_RISE:
        _walk(img, t - T_SMOKE)
    elif t < T_CARD:
        _rise(img, t - T_RISE)
    elif t < T_FACE:
        _card(img, 0.0, phase(t, T_CARD, T_CARD + 0.08))        # a frozen frame under the card
    elif t < T_WHEEL:
        _faceoff(img, t - T_FACE)
    elif t < T_TURN:
        _wheel(img, t - T_WHEEL)
    else:
        _faceoff(img, t - T_FACE, turn=True)
