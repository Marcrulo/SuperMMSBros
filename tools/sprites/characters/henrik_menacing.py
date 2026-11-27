"""Henrik's menace effect (docs/specs/characters/henrik.md#pointing-and-susanne): turns the user's
animated GIF into a strip of pixel frames the game draws behind him while he points.

The source GIF is the user's own download (license unknown), so the strip is not in git
(super-mms-bros/.gitignore); without it the game simply leaves the effect out.

Usage: python3 -I tools/sprites/characters/henrik_menacing.py <source.gif> <out.png>
"""
import sys

from PIL import Image, ImageSequence

HEIGHT = 40          # game px; the width follows the GIF's aspect


def strip(source, out):
    gif = Image.open(source)
    w = round(gif.width * HEIGHT / gif.height)
    frames = []
    for frame in ImageSequence.Iterator(gif):
        small = frame.convert("RGBA").resize((w, HEIGHT), Image.LANCZOS)
        px = small.load()
        for y in range(HEIGHT):
            for x in range(w):
                r, g, b, a = px[x, y]
                px[x, y] = (r, g, b, 255) if a >= 128 else (0, 0, 0, 0)   # crisp pixel edges
        frames.append(small)
    sheet = Image.new("RGBA", (w * len(frames), HEIGHT))
    for i, frame in enumerate(frames):
        sheet.paste(frame, (i * w, 0))
    sheet.save(out)
    print(f"{len(frames)} frames of {w}x{HEIGHT}")


if __name__ == "__main__":
    strip(sys.argv[1], sys.argv[2])
