"""Join the rendered scenes into out/trailer.mp4 and out/trailer_compare.mp4 (ours | the reference).

The scene videos are concatenated (video only); the audio is the reference's, laid over the whole
with every scene's SFX mixed in at its place, so there are no seams. Run after common.render().

    cd tools/trailer && python3 join.py
"""
import importlib
import subprocess
from pathlib import Path

from common import OUT, REF, sfx_mix

LENGTH = 99.7


def main() -> None:
    scenes = sorted(p.stem for p in Path(__file__).parent.glob("scene_[0-9][0-9]_*.py"))
    events = []
    for name in scenes:
        mod = importlib.import_module(name)
        events += [(mod.START + t, f, g) for t, f, g in getattr(mod, "SFX", [])]
    (OUT / "concat.txt").write_text("".join(f"file '{n}.mp4'\n" for n in scenes))
    extra, mix = sfx_mix(events, "[1:a]", 2)
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "concat", "-safe", "0", "-i", str(OUT / "concat.txt"),
                    "-t", str(LENGTH), "-i", str(REF), *extra, "-filter_complex", mix,
                    "-map", "0:v", "-map", "[aout]", "-c:v", "copy", "-c:a", "aac", "-b:a", "192k",
                    "-t", str(LENGTH), str(OUT / "trailer.mp4")], check=True)
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", str(OUT / "trailer.mp4"), "-t", str(LENGTH), "-i", str(REF),
                    "-filter_complex", "[0:v]scale=960:540,fps=30[a];[1:v]scale=960:540,fps=30[b];[a][b]hstack[v]",
                    "-map", "[v]", "-map", "0:a", "-c:v", "libx264", "-crf", "20", "-c:a", "copy",
                    "-t", str(LENGTH), str(OUT / "trailer_compare.mp4")], check=True)
    print(OUT / "trailer.mp4", OUT / "trailer_compare.mp4")


if __name__ == "__main__":
    main()
