"""Cuts an announcer recording (all the names in one clip) into one file per name
(docs/specs/menus.md#sound):
- the characters, in roster order: super-mms-bros/assets/sfx/announcer/slot_NN.wav;
- with --stages, the stages, in thumbnail order: super-mms-bros/assets/sfx/announcer/stages/<id>.wav.

The cut points are where the voice stops and starts again (silences under -35 dB of at least 80 ms,
found with ffmpeg's silencedetect). Each cut keeps 50 ms before the name and 80 ms after it, with a
short fade at both ends so nothing clicks, then goes through prepare_music.py --sfx (trimmed,
loudness-normalized like the menu sounds, 44.1 kHz).

Usage: python3 -I tools/gen_announcer.py [--stages] <recording.mp3>
"""

import os
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
OUT_DIR = os.path.join(HERE, "..", "super-mms-bros", "assets", "sfx", "announcer")
# Where each name is spoken in the recording (seconds): slots 1-14 in roster order.
NAMES = [
    (0.17, 1.24),    # Pia
    (1.55, 2.60),    # Gitte
    (2.83, 4.04),    # Trine
    (4.33, 5.43),    # Nina
    (5.78, 7.30),    # Michael Bech
    (7.65, 8.67),    # Henrik
    (9.01, 10.07),   # Stig
    (10.53, 11.63),  # Casper
    (12.03, 12.84),  # Kim
    (13.30, 14.45),  # Mette
    (14.74, 15.66),  # Mads
    (16.07, 17.66),  # Sjippepigen
    (18.00, 19.22),  # Fidusen
    (19.50, 20.73),  # Magnus
]
# Where each stage's name is spoken in the stage recording: in StageData.ALL_IDS order.
STAGES = [
    ("mms", 0.14, 2.48),            # MMS
    ("fc", 3.21, 5.00),             # Frederiksborgcenteret
    ("slot_sunset", 5.70, 7.66),    # Frederiksborg Castle Sunset
    ("cafe_station", 8.24, 9.90),   # Cafe Station
    ("lindevej", 10.42, 11.79),     # Lindevej
    ("cafe_slotsbio", 12.16, 14.41),  # Cafe Slotsbio
]
BEFORE = 0.05
AFTER = 0.08


def cut(source, clips, out_dir):
    """Each (name, start, end) in `clips` becomes out_dir/<name>.wav."""
    os.makedirs(out_dir, exist_ok=True)
    with tempfile.TemporaryDirectory() as scratch:
        for name, start, end in clips:
            begin = max(0.0, start - BEFORE)
            raw = os.path.join(scratch, f"{name}.wav")
            subprocess.run(
                ["ffmpeg", "-nostdin", "-hide_banner", "-loglevel", "error", "-y",
                 "-ss", f"{begin:.3f}", "-t", f"{end + AFTER - begin:.3f}", "-i", source,
                 "-af", "afade=t=in:d=0.02,areverse,afade=t=in:d=0.04,areverse",
                 "-ar", "44100", raw],
                check=True)
            target = os.path.join(out_dir, f"{name}.wav")
            subprocess.run(
                [sys.executable, "-I", os.path.join(HERE, "prepare_music.py"), "--sfx", raw, target],
                check=True)


def main(args):
    if args[0] == "--stages":
        cut(args[1], STAGES, os.path.join(OUT_DIR, "stages"))
    else:
        clips = [(f"slot_{i + 1:02d}", start, end) for i, (start, end) in enumerate(NAMES)]
        cut(args[0], clips, OUT_DIR)


if __name__ == "__main__":
    main(sys.argv[1:])
