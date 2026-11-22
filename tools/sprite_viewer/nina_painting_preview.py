"""Preview strip of Nina's painting smash for the sprite viewer (the game switches to the broken
strip and draws the shards itself, see characters/nina/painting_ability.gd and
painting_shards.gd; this repeats that so the viewer can show it). Drawn at game scale (1 px = 1
game px; sprites at ¾), one drawing per tick: a short charge, then the swing landing on its first
active frame (the painting breaks, the shards burst), then her standing while the shards fade.
Usage: python3 -I tools/sprite_viewer/nina_painting_preview.py <project_dir> <out_dir>
  writes <out_dir>/slot_04/painting_preview.png
"""
import sys
from pathlib import Path

from PIL import Image, ImageDraw

W, H, FEET = 120, 72, (44, 66)
CHARGE = 12                 # ticks of charge shown (drawings 6 ticks each)
SWING = [3, 4, 5, 5]        # ticks per neutral_special drawing (FighterVisuals.ANIMATIONS)
HIT = 3                     # the swing's tick the hit lands on (its first active frame)
HIT_AT = (19, -30)          # where the shards burst, from her feet (inside the hitbox)
# As in PaintingShards.
LIFE, FADE, GRAVITY = 36, 12, 0.25
OUTLINE = (26, 28, 44)
GOLD, SKY, GREEN, CANVAS = (214, 166, 58), (112, 170, 232), (100, 176, 72), (232, 222, 196)
PIECES = [((2.2, -3.0), (3, 1), GOLD), ((1.2, -3.6), (1, 3), GOLD), ((3.0, -1.6), (3, 1), GOLD),
          ((-0.8, -3.2), (1, 3), GOLD), ((0.4, -4.0), (3, 1), GOLD), ((1.8, -2.2), (2, 2), SKY),
          ((2.6, -2.8), (2, 2), GREEN), ((-0.4, -2.6), (2, 2), CANVAS), ((3.4, -0.8), (2, 2), SKY),
          ((0.9, -1.8), (2, 2), GREEN)]


def frames(path, n):
    img = Image.open(path).convert("RGBA")
    w = img.width // n
    return [img.crop((i * w, 0, (i + 1) * w, img.height)) for i in range(n)]


def swing_drawing(tick):
    t = 0
    for i, ticks in enumerate(SWING):
        t += ticks
        if tick < t:
            return i
    return len(SWING) - 1


def main(project, out_dir):
    d = Path(project) / "assets/fighters/slot_04"
    charge = frames(d / "fighter_neutral_special_charge.png", 2)
    whole = frames(d / "fighter_neutral_special.png", 4)
    broken = frames(d / "fighter_neutral_special_broken.png", 4)
    idle = frames(d / "fighter_idle.png", 4)
    swing_len = sum(SWING)
    total = CHARGE + HIT + LIFE + 4
    sheet = Image.new("RGBA", (W * total, H), (0, 0, 0, 0))
    for tick in range(total):
        if tick < CHARGE:
            sprite = charge[(tick // 6) % 2]
        elif tick < CHARGE + swing_len:
            s = tick - CHARGE
            sprite = (broken if s >= HIT else whole)[swing_drawing(s)]
        else:
            sprite = idle[0]
        small = sprite.resize((sprite.width * 3 // 4, sprite.height * 3 // 4), Image.NEAREST)
        cell = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        cell.alpha_composite(small, (FEET[0] - small.width // 2, FEET[1] - small.height))
        age = tick - CHARGE - HIT
        if 0 <= age < LIFE:
            draw = ImageDraw.Draw(cell)
            alpha = 255 if age < LIFE - FADE else round(255 * (LIFE - age) / FADE)
            for (vx, vy), (sw, sh), color in PIECES:
                x = FEET[0] + HIT_AT[0] + vx * age - sw / 2
                y = FEET[1] + HIT_AT[1] + vy * age + GRAVITY * age * age / 2 - sh / 2
                x, y = round(x), round(y)
                draw.rectangle((x - 1, y - 1, x + sw, y + sh), fill=OUTLINE + (alpha,))
                draw.rectangle((x, y, x + sw - 1, y + sh - 1), fill=color + (alpha,))
        sheet.paste(cell, (tick * W, 0))
    out = Path(out_dir) / "slot_04"
    out.mkdir(parents=True, exist_ok=True)
    sheet.save(out / "painting_preview.png")
    print(out / "painting_preview.png", total, "drawings")


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
