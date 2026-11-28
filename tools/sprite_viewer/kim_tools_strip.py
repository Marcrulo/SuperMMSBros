"""Joins the frames of kim_tools_capture.gd into one strip per move for the sprite viewer.
Usage: python3 -I tools/sprite_viewer/kim_tools_strip.py <frames_dir> <previews_dir>
  writes <previews_dir>/slot_09/kim_<move>_preview.png
"""
import sys
from pathlib import Path

from PIL import Image


def main(frames_dir, previews_dir):
    out = Path(previews_dir) / "slot_09"
    out.mkdir(parents=True, exist_ok=True)
    for move in sorted(p for p in Path(frames_dir).iterdir() if p.is_dir()):
        frames = sorted(move.glob("f*.png"))
        first = Image.open(frames[0])
        strip = Image.new("RGBA", (first.width * len(frames), first.height))
        for i, f in enumerate(frames):
            strip.paste(Image.open(f).convert("RGBA"), (i * first.width, 0))
        strip.save(out / f"kim_{move.name}_preview.png")
        print(move.name, len(frames), "drawings")


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
