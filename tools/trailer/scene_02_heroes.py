"""Scene 2 (0:06.17-0:13.0): a hero close-up of each veteran - a ring of light, then their stage
behind them - and the four squaring up on MMS before a white flash into the logo."""
from PIL import Image

from common import (StageCam, ease_in_out, ease_out, hero, lerp, move_frame, move_length, phase, sprite_frame,
                    white)
import scene_01_veterans_run as s1

START, END = 6.17, 13.0

# shot starts, in scene seconds (reference cuts at 6.6, 8.27, 9.7, 11.27; flash 12.8)
T_MICHAEL, T_NINA, T_GITTE, T_GROUP, T_FLASH = 0.43, 2.10, 3.53, 5.10, 6.58

CLOSE_UPS = [
    # char, start, end, ring at (shot s), revealed by, zoom, stage camera
    ("michael", T_MICHAEL, T_NINA, 0.70, 1.15, (3.35, 3.6), StageCam("fc", 300, 150, 1.25)),
    ("nina", T_NINA, T_GITTE, 0.58, 0.98, (3.5, 3.75), StageCam("slot_sunset", 190, 150, 1.25)),
    ("gitte", T_GITTE, T_GROUP, 0.55, 0.95, (3.45, 3.7), StageCam("cafe_station", 270, 150, 1.25)),
]


def _entry(char: str, lt: float) -> tuple[float, float]:
    """Each veteran arrives differently, like the reference: slide in, rise in, drop in with a bounce."""
    if char == "michael":
        return lerp(1300, 40, ease_out(phase(lt, 0, 0.28))) - 25 * lt, 0
    if char == "nina":
        return -30, lerp(900, 0, ease_out(phase(lt, 0, 0.3)))
    # Gitte drops from above and settles with a small bounce
    p = phase(lt, 0, 0.42)
    y = -1100 * (1 - p) ** 2 if p < 1 else 0
    y -= 60 * max(0.0, (1 - abs(lt - 0.55) / 0.13)) if lt > 0.42 else 0
    return 20, y


# the group shot: who stands where on MMS (world x), facing, and when they swing (scene s)
CREW = [
    ("gitte", 168, 1, [("side_tilt", 5.55), ("side_tilt", 6.05)]),
    ("nina", 216, 1, [("up_tilt", 6.2)]),
    ("michael", 268, -1, [("jab", 5.8)]),
    ("casper", 316, -1, [("jab", 5.4), ("side_tilt", 6.15)]),
]


def _group(img: Image.Image, t: float) -> None:
    lt = t - T_GROUP
    zoom = lerp(2.4, 2.58, ease_in_out(phase(lt, 0, T_FLASH - T_GROUP + 0.2)))
    cam = StageCam("mms", 242, 170, zoom)
    cam.back(img)
    for char, x, facing, swings in CREW:
        spr = sprite_frame(char, "idle", lt + x * 0.01, 7.5)
        for name, at in swings:
            if at <= t < at + move_length(name, 1.6):
                spr = move_frame(char, name, t - at, slow=1.6)
        cam.fighter(img, spr, x, 192, facing)
    cam.front(img)


def draw(t: float, img: Image.Image) -> None:
    if t < T_MICHAEL:                       # Casper, carried over from scene 1
        s1._close_up(img, (s1.END - s1.T_CLOSE) + t)
    elif t < T_GROUP:
        for char, t0, t1, ring, reveal, zoom, cam in CLOSE_UPS:
            if t0 <= t < t1:
                lt = t - t0
                hero(img, lt, char, cam, ring_at=ring, reveal_by=reveal, zoom=zoom, dur=t1 - t0,
                     offset=_entry(char, lt))
    else:
        _group(img, t)
    white(img, phase(t, T_FLASH - 0.12, T_FLASH + 0.12))
