"""Fidusen's own drawings for the 64 px sprite generator (docs/specs/characters/fidusen.md#look).

Loaded by tools/gen_fighter_sprites64.py; the hooks at the bottom say which looks use it."""
from sprites import body  # noqa: F401
from sprites.body import *  # noqa: F401,F403  (the shared body, poses, drawing)
from sprites.weapons import *  # noqa: F401,F403


BANANA = ((246, 214, 60), (206, 160, 30), (255, 240, 140))
BANANA_TIP = (110, 74, 34)
BOOK_COVER = ((178, 46, 52), (124, 28, 40), (220, 82, 80))
BOOK_PAGES = ((240, 236, 222), (200, 194, 178))


def peel_image():
    """A banana peel lying on the floor (16×8): a stub in the middle, three floppy flaps."""
    f = Frame()
    body = {}
    # Two flaps drooping to the sides, a shorter one in front, all from the top of the peel.
    for a, b, w in (((7.5, 3.6), (2.2, 6.8), 2.8), ((8.5, 3.6), (13.8, 6.8), 2.8),
                    ((8, 3.8), (9.2, 6.8), 2.6)):
        f.part(shaded(segment_pixels(a, b, w), w, *BANANA))
    stub = {(x, y): BANANA[1] for (x, y) in segment_pixels((8, 3.2), (8, 1.2), 1.8)}
    stub.update({(x, y): BANANA_TIP for (x, y) in segment_pixels((8, 1.6), (8, 0.8), 1.8)})
    f.part(stub)
    img = Image.new("RGBA", (16, 8), (0, 0, 0, 0))
    for (x, y), color in f.px.items():
        if 0 <= x < 16 and 0 <= y < 8:
            img.putpixel((x, y), color + (255,))
    return img


def book_image():
    """A book, 3 drawings of 16×16 each turned 120° further (it spins): a red cover with white
    page edges."""
    out = Image.new("RGBA", (48, 16), (0, 0, 0, 0))
    for i in range(3):
        f = Frame()
        a = math.radians(120 * i + 15)
        ux, uy = math.cos(a), math.sin(a)        # along the spine
        vx, vy = -uy, ux                          # across the cover
        px = {}
        for y in range(16):
            for x in range(16):
                dx, dy = x + 0.5 - 8, y + 0.5 - 8
                u, v = dx * ux + dy * uy, dx * vx + dy * vy
                if abs(u) <= 5.2 and abs(v) <= 4.0:
                    if v > 2.6:
                        px[(x, y)] = BOOK_PAGES[0] if u > -4 else BOOK_PAGES[1]
                    else:
                        px[(x, y)] = BOOK_COVER[2] if v < -2.6 else BOOK_COVER[0] \
                            if abs(u) < 4 else BOOK_COVER[1]
        f.part(px)
        frame = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
        for (x, y), color in f.px.items():
            if 0 <= x < 16 and 0 <= y < 16:
                frame.putpixel((x, y), color + (255,))
        out.paste(frame, (i * 16, 0))
    return out


# Fidusen's drop (down special: bend, drop, crouch, rise, stand) and throw (side special: wind
# back, throw over the shoulder, follow-through, stand).
FIDUSEN_ANIMATIONS = {
    "down_special": [pose(crouch=1, lean=1, fa=0.5, fe=0.6, ba=-0.3),
                     pose(crouch=3, lean=2, ft=0.9, fk=1.7, bt=0.5, bk=1.5, fa=0.9, fe=0.2,
                          reach=0.6, ba=-0.2),
                     pose(crouch=3, lean=2, ft=0.9, fk=1.7, bt=0.5, bk=1.5, fa=0.7, fe=0.4,
                          ba=-0.2),
                     pose(crouch=1, lean=1, ft=0.4, fk=0.8, bt=0.2, bk=0.6, fa=0.4, fe=0.6),
                     pose()],
    "side_special": [pose(lean=-2, fa=-2.0, fe=0.8, ba=0.6, ft=0.3, bt=-0.3),
                     pose(lean=1, fa=2.0, fe=0.1, reach=0.8, ba=-0.6, ft=0.45, fk=0.2,
                          bt=-0.45, bk=0.2),
                     pose(lean=2, fa=1.2, fe=0.1, reach=1.0, ba=-0.7, ft=0.5, fk=0.2,
                          bt=-0.5, bk=0.2),
                     pose(fa=0.6, fe=0.6, ft=0.15, bt=-0.15)],
}


# --- Eating a banana (his signature move on the character select) -------------------------------

FLESH = ((250, 240, 200), (226, 210, 160))


def held_banana(fist, look):
    """A banana in his front fist, peeled: the pale fruit standing up out of the fist ("low"
    whole, "bitten" a bite shorter, at his mouth for a "bite"), the peel's three yellow flaps
    hanging down over his fist, its brown stub under it; "peel" only the empty peel."""
    fx, fy = round(fist[0]), round(fist[1])
    out = {}
    fruit = {"low": 7, "bite": 6, "bitten": 4, "peel": 0}[look]
    for k in range(fruit):
        for dx in (-1, 0, 1):
            if k == fruit - 1 and dx != 0:
                continue                          # a rounded tip
            out[(fx + dx, fy - 3 - k)] = FLESH[1] if dx == 1 else FLESH[0]
    # The flaps: from the top of the fist out and down on both sides, one in front.
    for x0, dx in ((-2, -1), (2, 1)):
        for k in range(4):
            out[(fx + x0 + (dx if k >= 2 else 0), fy - 2 + k)] = BANANA[0] if k < 2 else BANANA[1]
    for k in range(3):
        out[(fx, fy - 2 + k)] = BANANA[2] if k == 0 else BANANA[0]
    out[(fx, fy + 3)] = BANANA_TIP
    return out


EAT_LOW = dict(fa=0.65, fe=1.5)
EAT_POSES = [pose(banana="low", **EAT_LOW),
             pose(banana="bite", face="shut", head_dy=-1),
             pose(banana="bitten", bob=1, **EAT_LOW),
             pose(banana="peel", fa=0.9, fe=0.9, reach=0.4)]
# The banana, in his front fist (at his mouth for a bite).
PROPS["banana"] = dict(
    to_mouth=lambda value: value == "bite",
    hand=lambda pose, fist, neck, sipping: held_banana(fist, pose["banana"]))


# --- The pounce (side special) --------------------------------------------------------------------

POUNCE_KNEES_UP = dict(crouch=1, ft=1.2, fk=1.8, bt=0.9, bk=1.6)
# Crouched to spring; leaping, stretched out flat, arms reaching, legs trailing; clinging, both
# arms gripping; the strike, front fist driven forward; kicking off backward, tucked.
POUNCE_POSES = [pose(crouch=4, lean=2, ft=1.1, fk=2.1, bt=0.7, bk=1.8, fa=-0.6, fe=0.8, ba=-0.8,
                     be=0.6),
                pose(lean=3, fa=1.6, fe=0.1, reach=1.5, ba=1.4, be=0.2, ft=-0.5, fk=0.6, bt=-0.9,
                     bk=0.8),
                pose(fa=1.2, fe=0.9, ba=1.0, be=1.0, **POUNCE_KNEES_UP),
                pose(lean=3, fa=1.45, fe=0.0, reach=1.8, ba=-0.8, face="shut", **POUNCE_KNEES_UP),
                pose(crouch=1, lean=-2, ft=0.9, fk=1.6, bt=0.6, bk=1.6, fa=-0.6, fe=0.8, ba=-1.0,
                     be=0.6)]


def pose_strip(c, poses):
    """The drawings of `poses` side by side."""
    p = looks.palette(c)
    heads = {face: looks.build_head(c, face) for face in ("normal", "shut", "hurt")}
    frames = [body.draw_frame(ps, c, p, heads) for ps in poses]
    w, h = frames[0].size
    strip = Image.new("RGBA", (w * len(frames), h), (0, 0, 0, 0))
    for i, frame in enumerate(frames):
        strip.paste(frame, (i * w, 0))
    return strip


def eat_strip(c):
    """`fighter_eat.png`: the eating drawings side by side."""
    return pose_strip(c, EAT_POSES)


def applies(c):
    return c.get("peel")


def animations(c):
    return dict(FIDUSEN_ANIMATIONS)


def extra_files(c, out, strips):
    peel_image().save(out / "peel.png")
    book_image().save(out / "projectile.png")
    eat_strip(c).save(out / "fighter_eat.png")
    pose_strip(c, POUNCE_POSES).save(out / "fighter_pounce.png")
