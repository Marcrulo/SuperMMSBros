"""Cuts the announcer's match calls (docs/specs/match-and-stage.md#countdown, #game) out of the
user's recordings into super-mms-bros/assets/sfx/announcer/<call>.wav:

- the "extra" recording: "And the winner is..." (its first phrase);
- the "fight" recording: "Three", "Two", "One", "Fight!"
  (cut where the voice stops and starts again, as in gen_announcer.py);
- the "game" recording, "GAME!", used whole.

Each cut keeps 50 ms before and 80 ms after, with short fades, then goes through
prepare_music.py --sfx (trimmed, loudness-normalized like the menu sounds, 44.1 kHz).

Usage: python3 -I tools/gen_announcer_calls.py <extra_announcer.mp3> <fight.mp3> <game.mp3>
"""

import os
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
OUT_DIR = os.path.join(HERE, "..", "super-mms-bros", "assets", "sfx", "announcer")
# Where each call is spoken (seconds; ffmpeg silencedetect at -35 dB).
EXTRA_CALLS = [("winner_is", 0.12, 2.32)]
FIGHT_CALLS = [
    ("three", 0.15, 0.95),
    ("two", 1.40, 2.26),
    ("one", 2.71, 3.55),
    ("fight", 4.03, 4.74),
]
BEFORE = 0.05
AFTER = 0.08


def cut(source, start, end, target, scratch):
    begin = max(0.0, start - BEFORE)
    wav = os.path.join(scratch, os.path.basename(target))
    timing = [] if end is None else ["-ss", f"{begin:.3f}", "-t", f"{end + AFTER - begin:.3f}"]
    subprocess.run(
        ["ffmpeg", "-nostdin", "-hide_banner", "-loglevel", "error", "-y", *timing, "-i", source,
         "-af", "afade=t=in:d=0.02,areverse,afade=t=in:d=0.04,areverse", "-ar", "44100", wav],
        check=True)
    subprocess.run(
        [sys.executable, "-I", os.path.join(HERE, "prepare_music.py"), "--sfx", wav, target],
        check=True)


def main(extra, fight, game):
    os.makedirs(OUT_DIR, exist_ok=True)
    with tempfile.TemporaryDirectory() as scratch:
        for source, calls in [(extra, EXTRA_CALLS), (fight, FIGHT_CALLS)]:
            for name, start, end in calls:
                cut(source, start, end, os.path.join(OUT_DIR, name + ".wav"), scratch)
        cut(game, 0.0, None, os.path.join(OUT_DIR, "game.wav"), scratch)


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2], sys.argv[3])
