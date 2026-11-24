"""Magnus's own drawings for the 64 px sprite generator (docs/specs/characters/magnus.md#look).

Loaded by tools/gen_fighter_sprites64.py; the hooks at the bottom say which looks use it."""
import math

from PIL import Image

import fighter64_looks as looks
from sprites import body  # noqa: F401
from sprites.body import *  # noqa: F401,F403  (the shared body, poses, drawing)
from sprites.weapons import *  # noqa: F401,F403


# --- The Naruto run ------------------------------------------------------------------------------

# Body leaning far forward, head low and forward, both arms stretched straight back behind him
# (about level with the shoulders), long strides.
NARUTO_ARMS = dict(fa=-1.65, fe=-0.05, ba=-1.5, be=-0.05)


def naruto_run_pose(i):
    phase = i / 6 * 2 * math.pi
    s = math.sin(phase)
    return pose(lean=8, crouch=2, head_dx=1, head_dy=2, bob=-round(abs(math.cos(phase))),
                ft=0.15 + 0.95 * s, bt=0.15 - 0.95 * s,
                fk=0.35 + max(0, -s) * 1.3, bk=0.35 + max(0, s) * 1.3,
                fa=NARUTO_ARMS["fa"] + 0.08 * s, fe=NARUTO_ARMS["fe"],
                ba=NARUTO_ARMS["ba"] - 0.08 * s, be=NARUTO_ARMS["be"])


NARUTO_ANIMATIONS = {"run": [naruto_run_pose(i) for i in range(6)]}


# --- The Avatar State (avatar.png) ---------------------------------------------------------------

# Glowing eyes: the eye white and iris roles in a pale cyan-white.
GLOW_WHITE = (150, 238, 255)
GLOW_IRIS = (250, 255, 255)
AVATAR_POSES = [
    # The rise: upright, arms spread low at his sides, legs together, feet off the floor.
    pose(crouch=-3, fa=0.75, fe=-0.15, ba=-0.75, be=0.15, ft=0.05, fk=0.25, bt=-0.05, bk=0.3),
    # The flight: leaning into it, arms back, legs trailing.
    pose(crouch=-2, lean=7, head_dx=1, head_dy=1, fa=-1.7, fe=-0.1, ba=-1.55, be=-0.1,
         ft=-0.35, fk=0.5, bt=-0.6, bk=0.4),
]


def avatar_image(c):
    """His Avatar State strip: the rise and flight drawings, eyes glowing."""
    p = dict(looks.palette(c))
    p["W"], p["B"] = GLOW_WHITE, GLOW_IRIS
    heads = {face: looks.build_head(c, face) for face in ("normal", "shut", "hurt")}
    frames = [draw_frame(ps, c, p, heads) for ps in AVATAR_POSES]
    w, h = frames[0].size
    out = Image.new("RGBA", (w * len(frames), h), (0, 0, 0, 0))
    for i, frame in enumerate(frames):
        out.paste(frame, (i * w, 0))
    return out


# --- Faces: crying and angry (cry.png, angry.png) --------------------------------------------

# Extra pixel roles for his faces: tears, a wailing mouth, a flushed face, the anger mark.
TEAR = (150, 210, 255)
TEAR_DEEP = (80, 150, 235)
RED_SKIN, RED_SHADE, RED_LIGHT = (226, 92, 70), (184, 60, 50), (240, 128, 102)
ANGER = (225, 30, 40)
EYES = [(18, 19), (24, 25)]  # Each eye's two columns (rows 6–7), behind the glasses.
MOUTH_ROWS, MOUTH_COLS = range(10, 14), range(19, 28)


def _clear_mouth(cells):
    """The usual grin back to plain skin."""
    for r in MOUTH_ROWS:
        for col in MOUTH_COLS:
            if cells.get((r, col)) in ("O", "T"):
                cells[(r, col)] = "S"


def cry_head(c):
    """Eyes squeezed shut, tear streaks down both cheeks, the mouth open in a wail."""
    behind, cells = looks.build_head(c)
    cells = dict(cells)
    for cols in EYES:
        for col in cols:
            cells[(6, col)] = "S"
            cells[(7, col)] = "O"
    _clear_mouth(cells)
    looks.paint(cells, [(10, 21, "OOO"), (11, 20, "OmmmO"), (12, 20, "OmmmO"), (13, 21, "OOO")])
    for r, deep in [(9, False), (10, True), (11, False), (12, True)]:
        cells[(r, 18)] = "2" if deep else "1"
        cells[(r, 26)] = "2" if deep else "1"
    cells[(9, 19)] = "1"
    cells[(9, 25)] = "1"
    return behind, cells


def angry_head(c):
    """The whole face flushed red, brows slanting down to the middle, a glare, gritted teeth with
    the corners pulled down, and an anger mark by the top of his head."""
    behind, cells = looks.build_head(c)
    red = {"S": "3", "X": "3", "s": "4", "L": "5"}
    cells = {k: red.get(ch, ch) for k, ch in cells.items()}
    for cols in EYES:
        for col in cols:
            cells[(6, col)] = "O"
    for r in MOUTH_ROWS:
        for col in MOUTH_COLS:
            if cells.get((r, col)) in ("O", "T"):
                cells[(r, col)] = "3"
    looks.paint(cells, [(11, 21, "OOOOO"), (12, 20, "OTTTTTO"), (13, 19, "OO...OO"),
                        (13, 21, "OOOOO")])
    # Brows: high at the outside, low over the nose, across the glasses' tops.
    looks.paint(cells, [(3, 16, "OO"), (4, 17, "OOOO"), (5, 19, "OO"),
                        (3, 25, "OO"), (4, 23, "OOOO"), (5, 23, "OO")])
    looks.paint(cells, [(-2, 25, "9.9"), (-1, 24, "99.99"), (1, 24, "99.99"), (2, 25, "9.9")])
    return behind, cells


def _face_palette(c):
    p = dict(looks.palette(c))
    p.update({"1": TEAR, "2": TEAR_DEEP, "3": RED_SKIN, "4": RED_SHADE, "5": RED_LIGHT,
              "9": ANGER})
    return p


def _strip(c, poses, head):
    p = _face_palette(c)
    heads = {face: head for face in ("normal", "shut", "hurt")}
    frames = [draw_frame(ps, c, p, heads) for ps in poses]
    w, h = frames[0].size
    out = Image.new("RGBA", (w * len(frames), h), (0, 0, 0, 0))
    for i, frame in enumerate(frames):
        out.paste(frame, (i * w, 0))
    return out


# Crying: the lip wobbles (head a little down, arms hanging), two wails (head tipped back, fists
# clenched at his sides, a bob between them), a sniffle.
CRY_POSES = [
    pose(head_dy=1, fa=0.2, fe=0.1, ba=-0.2, be=0.1),
    pose(lean=-1, head_dx=-1, head_dy=-1, fa=0.35, fe=-0.1, ba=-0.35, be=-0.1, ft=0.15, bt=-0.15),
    pose(lean=-1, head_dx=-1, bob=1, fa=0.45, fe=-0.15, ba=-0.45, be=-0.15, ft=0.15, bt=-0.15),
    pose(head_dy=1, fa=0.25, fe=0.2, ba=-0.2, be=0.2),
]


def cry_image(c):
    return _strip(c, CRY_POSES, cry_head(c))


def angry_image(c):
    """The down special's drawings, then the dive's, with the angry face."""
    poses = body.ANIMATIONS["down_special"] + body.ANIMATIONS["down_special_dive"]
    return _strip(c, poses, angry_head(c))


def applies(c):
    return c.get("naruto_run") or c.get("avatar")


def animations(c):
    return dict(NARUTO_ANIMATIONS) if c.get("naruto_run") else {}


def extra_files(c, out, strips):
    if c.get("avatar"):
        avatar_image(c).save(out / "avatar.png")
        cry_image(c).save(out / "cry.png")
        angry_image(c).save(out / "angry.png")
