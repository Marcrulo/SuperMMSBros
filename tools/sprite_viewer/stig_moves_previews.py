"""Stig's holy fire (Side+B) and angel form (Up+B) for the sprite viewer, joined from real game
frames (stig_moves_capture.gd).
Usage: python3 -I tools/sprite_viewer/stig_moves_previews.py <frames_dir> <out_dir>
  (<frames_dir> = the capture's out_dir) writes <out_dir>/slot_07/holy_fire_preview.png and
  angel_preview.png (every tick; the angel every 2nd).
"""
import sys
from pathlib import Path

from PIL import Image


def strip(folder, every=1):
    frames = [Image.open(f).convert("RGBA") for f in sorted(Path(folder).glob("f*.png"))][::every]
    w, h = frames[0].size
    out = Image.new("RGBA", (w * len(frames), h), (0, 0, 0, 0))
    for i, f in enumerate(frames):
        out.paste(f, (i * w, 0))
    return out


def main(frames_dir, out_dir):
    out = Path(out_dir) / "slot_07"
    out.mkdir(parents=True, exist_ok=True)
    strip(Path(frames_dir) / "holy_fire").save(out / "holy_fire_preview.png")
    strip(Path(frames_dir) / "angel", 2).save(out / "angel_preview.png")


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
