"""Preview strips of Henrik's moustache lasso (Up+B) for the sprite viewer, joined from real game
frames made by henrik_moustache_capture.gd (one picture per tick).
Usage: python3 -I tools/sprite_viewer/henrik_moustache_strip.py <frames_dir> <out_dir>
  writes <out_dir>/slot_06/moustache_{catch,ledge,miss}_preview.png
"""
import sys
from pathlib import Path

from PIL import Image


def main(frames_dir, out_dir):
    out = Path(out_dir) / "slot_06"
    out.mkdir(parents=True, exist_ok=True)
    for scene in ("catch", "ledge", "miss"):
        frames = [Image.open(p).convert("RGBA") for p in sorted((Path(frames_dir) / scene).glob("f*.png"))]
        w, h = frames[0].size
        strip = Image.new("RGBA", (w * len(frames), h), (0, 0, 0, 0))
        for i, f in enumerate(frames):
            strip.paste(f, (i * w, 0))
        strip.save(out / f"moustache_{scene}_preview.png")
        print(scene, len(frames), "frames")


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
