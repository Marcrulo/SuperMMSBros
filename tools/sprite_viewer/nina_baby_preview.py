"""Preview strips of Nina's baby launch (Up+B) for the sprite viewer, joined from the real game
frames nina_baby_capture.gd saved.
Usage: python3 -I tools/sprite_viewer/nina_baby_preview.py <frames_dir> <out_dir>
  writes <out_dir>/slot_04/{baby_hit,baby_floor}_preview.png
"""
import sys
from pathlib import Path

from PIL import Image


def main():
    frames_dir, out_dir = Path(sys.argv[1]), Path(sys.argv[2]) / "slot_04"
    out_dir.mkdir(parents=True, exist_ok=True)
    for name in ("baby_hit", "baby_floor"):
        frames = [Image.open(f).convert("RGBA") for f in sorted((frames_dir / name).glob("f*.png"))]
        w, h = frames[0].size
        strip = Image.new("RGBA", (w * len(frames), h), (0, 0, 0, 0))
        for i, f in enumerate(frames):
            strip.paste(f, (i * w, 0))
        strip.save(out_dir / f"{name}_preview.png")


if __name__ == "__main__":
    main()
