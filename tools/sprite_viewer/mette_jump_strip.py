"""Joins the frames of mette_jump_capture.gd into one strip for the sprite viewer.
Usage: python3 -I tools/sprite_viewer/mette_jump_strip.py <frames_dir> <previews_dir> <red|green|blue>
  writes <previews_dir>/slot_10/mette_jump_<potion>_preview.png
"""
import sys
from pathlib import Path

from PIL import Image


def main(frames_dir, previews_dir, potion):
    frames = sorted(Path(frames_dir).glob("f*.png"))
    first = Image.open(frames[0])
    strip = Image.new("RGBA", (first.width * len(frames), first.height))
    for i, f in enumerate(frames):
        strip.paste(Image.open(f).convert("RGBA"), (i * first.width, 0))
    out = Path(previews_dir) / "slot_10"
    out.mkdir(parents=True, exist_ok=True)
    strip.save(out / f"mette_jump_{potion}_preview.png")
    print(len(frames), "drawings")


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2], sys.argv[3])
