"""Trine's coffee splash at game scale for the sprite viewer: her drawings timed like the game, with
the splash and droplets the game draws over her head (SplashAbility.draw), every tick.
Usage: python3 -I tools/sprite_viewer/trine_splash_preview.py <fighters_dir> <previews_dir>
  writes <previews_dir>/slot_03/trine_splash_preview.png
"""
import math
import sys
from pathlib import Path

from PIL import Image, ImageDraw

# characters/trine/moves/up_special.tres and splash_ability.gd
STARTUP, ACTIVE, RECOVERY = 8, 6, 14
AT = (12, -48)
MUG_TOP = (15, -35)
COFFEE, CREST, OUTLINE = (92, 56, 34, 255), (150, 100, 62, 255), (40, 24, 16, 255)
SPIKES = [(-1.0, 7), (-0.5, 10), (0.0, 12), (0.5, 10), (1.0, 7)]
DROPS = [(-1.6, -1.4), (-1.1, -2.0), (-0.6, -2.5), (-0.2, -2.8), (0.25, -2.7), (0.7, -2.4),
         (1.15, -1.9), (1.6, -1.3)]
DROP_GRAVITY = 0.25
SCALE = 0.75                                        # 64 px frames drawn at 48
W, H, FEET = 120, 120, (60, 104)
FLOOR = (96, 104, 112, 255)


def drawing(tick):
    return 0 if tick <= 8 else 1 if tick <= 11 else 2 if tick <= 18 else 3


def rect(d, x, y, w, h, color, alpha=1.0):
    c = color[:3] + (round(color[3] * alpha),)
    d.rectangle((math.floor(x), math.floor(y), math.ceil(x + w) - 1, math.ceil(y + h) - 1), fill=c)


def box(d, x, y, w, h, color, pad=0.0, alpha=1.0):
    rect(d, x - pad, y - pad, w + 2 * pad, h + 2 * pad, color, alpha)


def burst(d, at, grow, outline):
    pad = 1.0 if outline else 0.0
    w, h = 6 + 14 * grow, 4 + 5 * grow
    mug = (FEET[0] + MUG_TOP[0], FEET[1] + MUG_TOP[1])
    k = math.sqrt(grow)
    at = (mug[0] + (at[0] - mug[0]) * k, mug[1] - 4 + (at[1] - mug[1] + 4) * k)
    steps = math.ceil(math.dist(mug, at))
    for i in range(steps + 1):
        f = i / max(steps, 1)
        px, py = mug[0] + (at[0] - mug[0]) * f, mug[1] + (at[1] - mug[1]) * f
        box(d, px - 1, py - 1, 2, 2, OUTLINE if outline else COFFEE, pad)
    for angle, full in SPIKES:
        ux, uy = math.sin(angle), -math.cos(angle)
        length = full * grow
        for i in range(int(length)):
            px, py = at[0] + ux * (h / 2 + i), at[1] + uy * (h / 2 + i)
            box(d, px - 1, py - 1, 2, 2, OUTLINE if outline else COFFEE, pad)
        tx, ty = at[0] + ux * (h / 2 + length), at[1] + uy * (h / 2 + length)
        box(d, tx - 1.5, ty - 1.5, 3, 3, OUTLINE if outline else CREST, pad)
    for row in range(int(h)):
        y = row - h / 2 + 0.5
        half = w / 2 * math.sqrt(max(0.0, 1 - (y / (h / 2)) ** 2))
        color = OUTLINE if outline else (CREST if row < h / 3 else COFFEE)
        box(d, at[0] - half, at[1] + y - 0.5, half * 2, 1, color, pad)


def drops(d, at, age, alpha):
    for vx, vy in DROPS:
        px = at[0] + vx * age
        py = at[1] + vy * age + DROP_GRAVITY * age * age / 2
        rect(d, px - 1.5, py - 1.5, 3, 3, OUTLINE, alpha)
        rect(d, px - 1, py - 1, 2, 2, COFFEE, alpha)
        rect(d, px - 1, py - 1, 1, 1, CREST, alpha)


def main(fighters_dir, previews_dir):
    strip = Image.open(Path(fighters_dir) / "slot_03" / "fighter_coffee_splash.png").convert("RGBA")
    n = strip.height
    size = round(n * SCALE)
    frames = []
    for tick in range(1, STARTUP + ACTIVE + RECOVERY + 1):
        frame = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        ImageDraw.Draw(frame).rectangle((0, FEET[1], W, FEET[1] + 2), fill=FLOOR)
        i = drawing(tick)
        sprite = strip.crop((i * n, 0, i * n + n, n)).resize((size, size), Image.NEAREST)
        frame.alpha_composite(sprite, (FEET[0] - size // 2, FEET[1] - size))
        fx = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        d = ImageDraw.Draw(fx)
        at = (FEET[0] + AT[0], FEET[1] + AT[1])
        t = tick - STARTUP
        if 1 <= t <= ACTIVE:
            burst(d, at, t / ACTIVE, True)
            burst(d, at, t / ACTIVE, False)
        age = t - ACTIVE
        if age >= 1:
            drops(d, at, age, max(0.0, 1 - age / (RECOVERY + 1)))
        frame.alpha_composite(fx)
        frames.append(frame)
    out = Image.new("RGBA", (W * len(frames), H), (0, 0, 0, 0))
    for k, frame in enumerate(frames):
        out.paste(frame, (k * W, 0))
    target = Path(previews_dir) / "slot_03"
    target.mkdir(parents=True, exist_ok=True)
    out.save(target / "trine_splash_preview.png")
    print(len(frames), "drawings")


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
