"""Preview strips of Magnus's game-drawn effects for the sprite viewer.
Most are joined from real game frames: the Avatar State (magnus_avatar_capture.gd, pass its
folder as <avatar_frames_dir>) and his four specials, crying, the aimed fireball, the fart burst
and the angry earth smash (magnus_moves_capture.gd, pass its folder as <moves_frames_dir>). The
card badge is a mock-up drawn here (1 px = 1 game px, 112×80).
Usage: python3 -I tools/sprite_viewer/magnus_previews.py <project_dir> <out_dir> <avatar_frames_dir> <moves_frames_dir>
  writes <out_dir>/slot_14/{avatar,cry,fireball,fart,angry,badge}_preview.png
"""
import sys
from pathlib import Path

from PIL import Image, ImageDraw

W, H = 112, 80
COLORS = [(77, 153, 255), (255, 128, 38), (230, 240, 255), (128, 173, 71)]   # water fire air earth


def strip(frames):
    w, h = frames[0].size
    out = Image.new("RGBA", (w * len(frames), h), (0, 0, 0, 0))
    for i, f in enumerate(frames):
        out.paste(f, (i * w, 0))
    return out


ICON = {0: [(2, 0, 1, 1), (1, 1, 3, 1), (0, 2, 5, 2), (1, 4, 3, 1)],
        1: [(2, 0, 1, 1), (1, 1, 2, 1), (1, 2, 3, 1), (0, 3, 5, 2)],
        2: [(0, 1, 4, 1), (3, 2, 1, 1), (1, 3, 4, 1)],
        3: [(0, 1, 5, 4)]}


def badge_frames(head):
    """A mock-up of his player card (no text): the elements light one by one, then all flash
    (the Avatar State)."""
    frames = []
    for step in range(5 + 8):
        f = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        d = ImageDraw.Draw(f)
        x0, y0 = 8, 25
        d.rectangle((x0, y0, x0 + 95, y0 + 29), fill=(26, 28, 44), outline=(219, 74, 92))
        d.rectangle((x0 + 4, y0 + 4, x0 + 25, y0 + 25), fill=(120, 40, 50))
        f.alpha_composite(head, (x0 + 5, y0 + 5))
        for e in range(4):
            ax, ay = x0 + 82 + (e % 2) * 6, y0 + 15 + (e // 2) * 6
            d.rectangle((ax, ay, ax + 4, ay + 4), fill=(26, 28, 44))
            if step >= 5:
                on = step % 2 == 0
                c = tuple(min(255, int(v + (255 - v) * (0.5 if on else 0))) for v in COLORS[e])
            else:
                c = COLORS[e] if e < step else (59, 64, 84)
            for rx, ry, rw, rh in ICON[e]:
                d.rectangle((ax + rx, ay + ry, ax + rx + rw - 1, ay + ry + rh - 1), fill=c)
        frames.append(f)
    return frames


def captured(frames_dir):
    """The game frames magnus_avatar_capture.gd saved, in order."""
    return [Image.open(f).convert("RGBA") for f in sorted(Path(frames_dir).glob("f*.png"))]


def main(project, out_dir, avatar_frames_dir, moves_frames_dir):
    sprites = Path(project) / "assets/fighters/slot_14"
    out = Path(out_dir) / "slot_14"
    out.mkdir(parents=True, exist_ok=True)
    load = lambda name: Image.open(sprites / name).convert("RGBA")
    strip(captured(avatar_frames_dir)).save(out / "avatar_preview.png")
    for move in ("cry", "fireball", "fart", "angry"):
        strip(captured(Path(moves_frames_dir) / move)).save(out / f"{move}_preview.png")
    idle = load("fighter_idle.png")
    head = idle.crop((23, 20, 43, 40))
    strip(badge_frames(head)).save(out / "badge_preview.png")


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4])
