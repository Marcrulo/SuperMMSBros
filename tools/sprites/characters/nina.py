"""Nina's own drawings for the 64 px sprite generator (docs/specs/characters/nina.md#look).

Loaded by tools/gen_fighter_sprites64.py; the hooks at the bottom say which looks use it."""
from sprites import body  # noqa: F401
from sprites.body import *  # noqa: F401,F403  (the shared body, poses, drawing)
from sprites.weapons import GUITAR_ANIMATIONS


# --- Nina's painting (her neutral special) ----------------------------------------------------

# A landscape in a gold frame, held by the middle of its bottom bar. Sizes in art px.
PAINT_W, PAINT_H, FRAME_W = 20, 16, 2
GOLD = ((214, 166, 58), (150, 104, 30), (250, 214, 110))      # base, shade, light
SKY = ((112, 170, 232), (176, 212, 242))                       # top, at the horizon
SUN = (255, 226, 92)
CLOUD = (244, 246, 250)
HILLS = ((60, 128, 52), (100, 176, 72))                        # far, near
TORN = (232, 222, 196)                                         # the torn canvas's rim


def _picture(t, s):
    """The canvas's color at (t, s): t 0..1 left to right, s 0..1 bottom to top."""
    if (t - 0.78) ** 2 + ((s - 0.74) * 0.8) ** 2 <= 0.11 ** 2:
        return SUN
    if (0.18 < t < 0.46 and abs(s - 0.80) < 0.07) or (0.25 < t < 0.40 and abs(s - 0.87) < 0.05):
        return CLOUD
    if s < 0.22 + 0.16 * math.cos((t - 0.30) * 4.2):
        return HILLS[1]
    if s < 0.34 + 0.10 * math.cos((t - 0.80) * 5.0):
        return HILLS[0]
    return SKY[1] if s < 0.55 else SKY[0]


def _hole(t, s):
    """0 outside the broken canvas's hole, 1 in its torn rim, 2 inside it (see through)."""
    dx, dy = (t - 0.50) * PAINT_W, (s - 0.52) * PAINT_H
    r = math.hypot(dx, dy)
    edge = 4.6 + 1.3 * math.sin(5 * math.atan2(dy, dx) + 0.7)
    return 2 if r <= edge else 1 if r <= edge + 1.2 else 0


def painting(grip, angle, opening=0):
    """The painting's pixels, held at `grip` (the middle of its bottom bar) and turned by `angle`
    degrees like the guitar (0 = hanging down from the grip, 180 = straight up: the picture
    upright). `opening` > 0 draws it broken: a hole torn through the canvas, the far bar snapped
    off."""
    a = math.radians(angle)
    ax, ay = -math.sin(a), math.cos(a)        # along: bottom bar -> top bar
    cx_, cy_ = -ay, ax                        # across: left -> right of the picture
    broken = opening > 0
    out = {}
    gx, gy = grip
    reach = PAINT_H + PAINT_W
    for y in range(int(gy) - reach, int(gy) + reach + 1):
        for x in range(int(gx) - reach, int(gx) + reach + 1):
            dx, dy = x + 0.5 - gx, y + 0.5 - gy
            u = dx * ax + dy * ay + 1.0       # 0..PAINT_H, bottom to top
            v = dx * cx_ + dy * cy_ + PAINT_W / 2  # 0..PAINT_W, left to right
            if not (0 <= u < PAINT_H and 0 <= v < PAINT_W):
                continue
            t, s = v / PAINT_W, u / PAINT_H
            frame = u < FRAME_W or u >= PAINT_H - FRAME_W or v < FRAME_W or v >= PAINT_W - FRAME_W
            if frame:
                if broken and u >= PAINT_H - FRAME_W and v > 7 + 3 * math.sin(u * 2.1):
                    continue                  # the far bar snapped off, a jagged end
                outer = u < 1 or u >= PAINT_H - 1 or v < 1 or v >= PAINT_W - 1
                lit = dx - dy > 0
                color = GOLD[1] if outer and not lit else GOLD[2] if outer else GOLD[0]
            else:
                hole = _hole(t, s) if broken else 0
                if hole == 2:
                    continue
                color = TORN if hole == 1 else _picture(t, s)
            out[(x, y)] = color
    return out


# Swung with Henrik's charge and overhead swing poses, only in the neutral special (no back spot).
PAINTING_ANIMATIONS = {name: GUITAR_ANIMATIONS[name]
                       for name in ("neutral_special_charge", "neutral_special")}
WEAPONS["painting"] = dict(draw=painting, animations=PAINTING_ANIMATIONS, back=None, choke=False)


def broken_strip(c):
    """The neutral special's 4 drawings with the painting broken (shown after the hit lands)."""
    p = looks.palette(c)
    heads = {face: looks.build_head(c, face) for face in ("normal", "shut", "hurt")}
    frames = []
    for ps in PAINTING_ANIMATIONS["neutral_special"]:
        ps = dict(ps)
        angle, front, choke, _ = ps["hold"]
        ps["hold"] = (angle, front, choke, 1)
        frames.append(draw_frame(ps, c, p, heads))
    w, h = frames[0].size
    strip = Image.new("RGBA", (w * len(frames), h), (0, 0, 0, 0))
    for i, frame in enumerate(frames):
        strip.paste(frame, (i * w, 0))
    return strip


# --- Nina's lullaby (her down special) --------------------------------------------------------

# The shared head's open grin (rows 10-13, columns 19-27 of the head grid), and the round "O"
# she sings with instead, centred under her nose.
GRIN = [(r, col) for r in range(10, 14) for col in range(19, 28)]
SING_MOUTH = [(11, 22), (11, 23), (11, 24),
              (12, 21), (12, 22), (12, 23), (12, 24), (12, 25),
              (13, 22), (13, 23), (13, 24)]
# Hands clasped at her chest (both forearms folded up in front).
CLASPED = dict(fa=0.55, fe=2.3, ba=0.45, be=2.2)
SINGING = [
    # 0: a breath in, hands rising to her chest.
    pose(bob=-0.5, fa=0.35, fe=1.4, ba=0.25, be=1.2),
    # 1-3: singing, eyes shut, head up, swaying back, upright, forward (shown 1, 2, 3, 2, ...).
    pose(sing=True, lean=-2, head_dx=-1, head_dy=-1, **CLASPED),
    pose(sing=True, head_dy=-1, **CLASPED),
    pose(sing=True, lean=2, head_dx=1, head_dy=-1, **CLASPED),
    # 4: done, hands lowering.
    pose(fa=0.3, fe=0.7, ba=0.2, be=0.6)]
SING_ANIMATIONS = {"down_special": SINGING}


def sing_head(heads):
    """The shut-eyed head with the grin turned into a round singing mouth."""
    behind, front = heads["shut"]
    front = dict(front)
    for key in GRIN:
        if front.get(key) in ("O", "T"):
            front[key] = "S"
    for key in SING_MOUTH:
        front[key] = "O"
    return behind, front


def draw_sing(ps, c, p, heads):
    """A singing drawing: the usual body, with the singing face."""
    ps = dict(ps, face="sing")
    del ps["sing"]
    return draw_frame(ps, c, p, dict(heads, sing=sing_head(heads)))


DRAWERS["sing"] = draw_sing


def applies(c):
    return c.get("lullaby") or c.get("weapon") == "painting"


def animations(c):
    return dict(SING_ANIMATIONS) if c.get("lullaby") else {}


def extra_files(c, out, strips):
    if c.get("weapon") == "painting":
        broken_strip(c).save(out / "fighter_neutral_special_broken.png")
