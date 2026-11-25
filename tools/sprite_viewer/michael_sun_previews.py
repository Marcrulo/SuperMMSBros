"""Michael's little sun and sunburn for the sprite viewer, joined from real game frames
(michael_sun_capture.gd: 5 suns in a row, 66 ticks each).
Usage: python3 -I tools/sprite_viewer/michael_sun_previews.py <frames_dir> <out_dir>
  (<frames_dir> = the capture's out_dir) writes <out_dir>/slot_05/michael_sun_preview.png (the
  first sun, every tick) and michael_sunburn_preview.png (standing before each sun and after the last: 0, 1, 2, 3
  suns of sunburn).
"""
import sys
from pathlib import Path

from PIL import Image

TICKS_PER_SUN = 66


def strip(frames):
    w, h = frames[0].size
    out = Image.new("RGBA", (w * len(frames), h), (0, 0, 0, 0))
    for i, f in enumerate(frames):
        out.paste(f, (i * w, 0))
    return out


def main(frames_dir, out_dir):
    src = Path(frames_dir) / "sun"
    frame = lambda t: Image.open(src / f"f{t:03d}.png").convert("RGBA")
    out = Path(out_dir) / "slot_05"
    out.mkdir(parents=True, exist_ok=True)
    strip([frame(t) for t in range(1, TICKS_PER_SUN + 1)]).save(out / "michael_sun_preview.png")
    idle = [1] + [k * TICKS_PER_SUN for k in range(1, 4)]
    strip([frame(t) for t in idle]).save(out / "michael_sunburn_preview.png")


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
