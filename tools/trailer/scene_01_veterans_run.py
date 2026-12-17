"""Scene 1 (0:00-0:06.17): the four veterans run in on black, one at a time, then together;
Casper turns to the camera and a ring of light sweeps across him."""
import math
import random

from PIL import Image, ImageDraw, ImageFilter

from common import (H, W, StageCam, add_light, glow, hero, background, clamp, ease_in_out, ease_out, lerp, paste_sprite, phase,
                    portrait, sprite_frame)

START, END = 0.0, 6.17

K = 12                  # sprite scale in the solo shots
FLOOR = 900             # where feet are, in the solo shots

# cut times (scene seconds), matched to the reference
T_CASPER, T_MICHAEL, T_NINA, T_GITTE, T_GROUP, T_CLOSE, T_RING = 0.15, 2.0, 2.6, 3.4, 4.1, 4.95, 5.5

_rng = random.Random(7)
STREAKS = [(_rng.uniform(0, W + 600), _rng.uniform(120, H - 60), _rng.uniform(1600, 3400),
            _rng.uniform(60, 320), _rng.randint(18, 55)) for _ in range(46)]


def _streaks(img: Image.Image, t: float, direction: int, strength: float = 1.0) -> None:
    """Faint horizontal speed lines sliding past, so a tracked runner reads as moving."""
    d = ImageDraw.Draw(img)
    for x0, y, speed, length, lum in STREAKS:
        x = (x0 - direction * t * speed) % (W + 600) - 300
        c = int(lum * strength)
        d.line([(x, y), (x + length, y)], fill=(c, c, int(c * 1.15), 255), width=3)


def _floor_glow(img: Image.Image, cx: float, y: float, w: float, a: int = 70) -> None:
    layer = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    ImageDraw.Draw(layer).ellipse([cx - w / 2, y - w * 0.07, cx + w / 2, y + w * 0.07], fill=(70, 90, 160, a))
    img.alpha_composite(layer.filter(ImageFilter.GaussianBlur(28)))


BALL = ["..####..",
        ".#ww#ww#",
        "#wwww#ww",
        "#w##wwww",
        "#w##ww##",
        "#wwwww##",
        ".#w##ww#",
        "..####.."]


def _ball() -> Image.Image:
    im = Image.new("RGBA", (8, 8), (0, 0, 0, 0))
    for y, row in enumerate(BALL):
        for x, ch in enumerate(row):
            if ch == "#":
                im.putpixel((x, y), (30, 30, 34, 255))
            elif ch == "w":
                im.putpixel((x, y), (240, 240, 236, 255))
    return im


BALL_IMG = _ball()


def _runner(img, t, char, enter_from, hold_x, k=K, fps=14, enter_time=0.35, drift=40):
    """A camera-tracked run: the runner slides in from off screen, then hovers around hold_x."""
    flip = enter_from == "right"
    direction = -1 if flip else 1
    _streaks(img, t, direction)
    off = -300 if not flip else W + 300
    x = lerp(off, hold_x, ease_out(phase(t, 0, enter_time))) + direction * drift * t
    _floor_glow(img, x, FLOOR, 560)
    paste_sprite(img, sprite_frame(char, "run", t, fps), k, x, FLOOR, flip=flip)
    return x, direction


def draw(t: float, img: Image.Image) -> None:
    if t < T_CASPER:
        return
    if t < T_MICHAEL:                         # Casper sprints left to right, the camera tracking him
        _runner(img, t - T_CASPER, "casper", "left", W * 0.42, enter_time=0.45)
    elif t < T_NINA:                          # Michael the other way, dribbling his football
        lt = t - T_MICHAEL
        x, d = _runner(img, lt, "michael", "right", W * 0.55, enter_time=0.25)
        bounce = abs(math.sin(lt * math.pi * 3.2))
        bx = x + d * 15 * K
        ball = BALL_IMG.rotate(-d * lt * 720, Image.NEAREST)
        paste_sprite(img, ball, K, bx, FLOOR - bounce * 70)
    elif t < T_GITTE:                         # Nina hops in from above-right, bounces twice and lands
        lt = t - T_NINA
        _streaks(img, lt, -1, 0.6)
        x, y, pose = W * 0.5, FLOOR, "idle"
        if lt < 0.32:                         # drops in from up high, off the right edge
            p = lt / 0.32
            x, y, pose = lerp(W * 1.05, W * 0.64, p), FLOOR - 750 * (1 - p) ** 2, "fall"
        elif lt < 0.58:                       # one springy bounce
            p = (lt - 0.32) / 0.26
            x, y, pose = lerp(W * 0.64, W * 0.5, p), FLOOR - 260 * 4 * p * (1 - p), "jump" if p < 0.5 else "fall"
        _floor_glow(img, x, FLOOR, 500)
        paste_sprite(img, sprite_frame("nina", pose, lt, 10), K, x, y, flip=True)
    elif t < T_GROUP:                         # Gitte charges in, scissors on her back
        _runner(img, t - T_GITTE, "gitte", "left", W * 0.5, enter_time=0.3, drift=60)
    elif t < T_CLOSE:                         # all four together, a wider tracked shot
        lt = t - T_GROUP
        _streaks(img, lt, 1, 0.8)
        k = 7
        floor = 830
        _floor_glow(img, W * 0.5, floor, 1500, 60)
        crew = [("gitte", 0.18, 0.16), ("nina", 0.39, 0.10), ("michael", 0.60, 0.05), ("casper", 0.81, 0.0)]
        for char, fx, delay in crew:
            p = ease_out(phase(lt, delay, delay + 0.45))
            x = lerp(-250 - (0.81 - fx) * 900, W * fx, p) + 25 * lt
            paste_sprite(img, sprite_frame(char, "run", lt + delay, 14), k, x, floor)
    else:                                     # Casper's close-up; a golden ring sweeps up, light floods in
        lt = t - T_CLOSE
        _close_up(img, lt)


CASPER_CAM = StageCam("mms", 240, 150, 1.25)   # the stage behind Casper's close-up (scene 2 continues it)


def _close_up(img: Image.Image, lt: float) -> None:
    hero(img, lt, "casper", CASPER_CAM, ring_at=T_RING - T_CLOSE, reveal_by=END - T_CLOSE, zoom=(3.7, 4.0),
         dur=END - T_CLOSE, offset=(lerp(-30, 10, phase(lt, 0, 1.2)), 0))
