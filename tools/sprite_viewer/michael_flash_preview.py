"""Michael's camera flash at game scale for the sprite viewer: his drawings timed like the game, with
the flash the game draws from his phone (FlashAbility.draw: a starburst and a cone of light up to
the hitbox's top, fading over 8 ticks), every tick.
Usage: python3 -I tools/sprite_viewer/michael_flash_preview.py <fighters_dir> <previews_dir>
  writes <previews_dir>/slot_05/michael_flash_preview.png
"""
import math
import sys
from pathlib import Path

from PIL import Image, ImageDraw

# characters/michael/moves/down_special.tres and flash_ability.gd
STARTUP, ACTIVE, RECOVERY = 12, 4, 20
HITBOX_CENTER, HITBOX_SIZE = (14, -30), (24, 56)
FLASH_AT = (13.1, -2.6)
FLASH_TICKS, RAYS, RAY_LENGTH = 8, 8, 14.0
LIGHT = (255, 255, 245)
SCALE = 0.75                                        # 64 px frames drawn at 48
W, H, FEET = 120, 120, (50, 104)
FLOOR = (96, 104, 112, 255)


def drawing(tick):
    return 0 if tick <= 6 else 1 if tick <= 12 else 2 if tick <= 16 else 3 if tick <= 28 else 4


def flash(d, t):
    fade = 1 - (t - 1) / FLASH_TICKS
    at = (FEET[0] + FLASH_AT[0], FEET[1] + FLASH_AT[1])
    left = HITBOX_CENTER[0] - HITBOX_SIZE[0] / 2
    top = HITBOX_CENTER[1] - HITBOX_SIZE[1] / 2
    right, bottom = left + HITBOX_SIZE[0], top + HITBOX_SIZE[1]
    wedge = [at] + [(FEET[0] + x, FEET[1] + y) for x, y in ((left, top), (right, top))]
    d.polygon(wedge, fill=LIGHT + (round(255 * 0.35 * fade),))
    length = RAY_LENGTH * fade
    for i in range(RAYS):
        a = 2 * math.pi * i / RAYS
        k = 1.0 if i % 2 == 0 else 0.55
        d.line((at, (at[0] + math.cos(a) * length * k, at[1] + math.sin(a) * length * k)),
               fill=LIGHT + (round(255 * fade),), width=2 if i % 2 == 0 else 1)
    r = 3 * max(fade, 0.4)
    d.ellipse((at[0] - r, at[1] - r, at[0] + r, at[1] + r), fill=LIGHT + (round(255 * fade),))


def main(fighters_dir, previews_dir):
    strip = Image.open(Path(fighters_dir) / "slot_05" / "fighter_camera_flash.png").convert("RGBA")
    n = strip.height
    size = round(n * SCALE)
    frames = []
    for tick in range(1, STARTUP + ACTIVE + RECOVERY + 1):
        frame = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        ImageDraw.Draw(frame).rectangle((0, FEET[1], W, FEET[1] + 2), fill=FLOOR)
        i = drawing(tick)
        sprite = strip.crop((i * n, 0, i * n + n, n)).resize((size, size), Image.NEAREST)
        frame.alpha_composite(sprite, (FEET[0] - size // 2, FEET[1] - size))
        t = tick - STARTUP
        if 1 <= t <= FLASH_TICKS:
            fx = Image.new("RGBA", (W, H), (0, 0, 0, 0))
            flash(ImageDraw.Draw(fx), t)
            frame.alpha_composite(fx)
        frames.append(frame)
    out = Image.new("RGBA", (W * len(frames), H), (0, 0, 0, 0))
    for k, frame in enumerate(frames):
        out.paste(frame, (k * W, 0))
    target = Path(previews_dir) / "slot_05"
    target.mkdir(parents=True, exist_ok=True)
    out.save(target / "michael_flash_preview.png")
    print(len(frames), "drawings")


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
