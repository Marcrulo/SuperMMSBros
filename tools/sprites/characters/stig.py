"""Stig's own drawings for the 64 px sprite generator (docs/specs/characters/stig.md#look).

Loaded by tools/gen_fighter_sprites64.py; the hooks at the bottom say which looks use it."""
from sprites import body  # noqa: F401
from sprites.body import *  # noqa: F401,F403  (the shared body, poses, drawing)
from sprites.weapons import *  # noqa: F401,F403


GOLD = ((226, 182, 56), (168, 120, 28), (255, 228, 128))
CROSS_FOOT = -6        # from the grip (the hand) back to the foot of the long beam, px
CROSS_TOP = 33         # from the grip to the top of the long beam
CROSS_BAR_AT = 27      # from the grip to the crossbar's middle (the top arm shorter than the side arms)
CROSS_ARM = 8          # crossbar arm length each side of the beam
CROSS_HALF = 1.8       # half the width of both beams


def cross(grip, angle, opening=0):
    """A solid gold Latin cross, held near the foot of its long beam at `grip` and pointing at
    `angle` (as the guitar: 0 = hanging straight down, -90 = forward, 180 = straight up): the
    crossbar sits near the far end, so it reads as a cross even when swung like a sword. Each
    pixel within 1 px of an edge is lit or shaded by which way that edge faces on screen."""
    a = math.radians(angle)
    ax, ay = -math.sin(a), math.cos(a)        # along, grip -> top
    cx_, cy_ = -ay, ax                        # across
    out = {}
    gx, gy = grip
    for y in range(int(gy) - 40, int(gy) + 41):
        for x in range(int(gx) - 40, int(gx) + 41):
            dx, dy = x + 0.5 - gx, y + 0.5 - gy
            u = dx * ax + dy * ay
            v = dx * cx_ + dy * cy_
            g = u - CROSS_BAR_AT
            beam = CROSS_FOOT <= u <= CROSS_TOP and abs(v) <= CROSS_HALF
            bar = abs(g) <= CROSS_HALF and abs(v) <= CROSS_ARM
            if not (beam or bar):
                continue
            # Edges (distance to it, outward direction in (along, across)).
            side = 1 if v > 0 else -1
            edges = []
            if beam:
                edges += [(u - CROSS_FOOT, (-1, 0)), (CROSS_TOP - u, (1, 0))]
                if not bar:
                    edges.append((CROSS_HALF - abs(v), (0, side)))
            if bar:
                edges.append((CROSS_ARM - abs(v), (0, side)))
                if not beam:
                    edges.append((CROSS_HALF - abs(g), (1 if g > 0 else -1, 0)))
            depth, (du, dv) = min(edges, key=lambda e: e[0])
            if depth > 1.0:
                out[(x, y)] = GOLD[0]
            else:
                sx, sy = du * ax + dv * cx_, du * ay + dv * cy_
                out[(x, y)] = GOLD[2] if sx - sy > 0 else GOLD[1]
    return out


# On his back diagonally like Gitte's scissors: the cross head up behind his neck, the foot
# poking out in front of his hip. Held by the foot of the long beam even where Henrik chokes
# up on the neck; never pointing below level, so in the follow-throughs the crossbar at the
# far end stays above the floor.
WEAPONS["cross"] = dict(draw=cross, animations=GUITAR_ANIMATIONS, back=((7, 9), 126), choke=False,
                        foot=CROSS_FOOT, lowest=-90)


# Praying (his signature move on the character select): hands folded at his chest, head bowed,
# eyes shut. 0 bringing the hands together; 1 praying; 2 the same, breathing (a pixel lower).
PRAY = dict(fa=0.2, fe=1.75, ba=-0.15, be=2.2, ft=0.05, fk=0.1, bt=-0.05, bk=0.1)
PRAY_POSES = [pose(fa=0.45, fe=1.7, ba=0.55, be=1.6, head_dy=0.5),
              pose(face="shut", head_dy=1, pray=True, **PRAY),
              pose(face="shut", head_dy=1, bob=1, pray=True, **PRAY)]


def praying_hands(fist, skin):
    """Folded hands over the front fist: two palms pressed together, fingers pointing up (a
    steeple 4 px wide narrowing to 2 at the tip), a dark line between the hands, outlined; the
    near hand lit, the far one shaded."""
    base, shade, light = skin
    fx, fy = round(fist[0]), round(fist[1])
    rows = [(-2, 1), (-2, 1), (-2, 1), (-2, 1), (-1, 0), (-1, 0)]   # columns (from, to), bottom up
    out = {}
    for k, (x0, x1) in enumerate(rows):
        y = fy + 1 - k
        for x in range(x0, x1 + 1):
            out[(fx + x, y)] = shade if x < 0 else light if x == x1 and x1 > 0 else base
        out[(fx + x0 - 1, y)] = OUTLINE
        out[(fx + x1 + 1, y)] = OUTLINE
    for x in range(-2, 2):
        out[(fx + x, fy + 2)] = OUTLINE
    out[(fx - 1, fy - 5)] = OUTLINE
    out[(fx, fy - 5)] = OUTLINE
    out.update({(fx - 2, fy - 4): OUTLINE, (fx + 1, fy - 4): OUTLINE})
    for k in range(1, 5):
        out[(fx - 1 if k >= 4 else fx - 1, fy + 1 - k)] = shade
    return out


# His folded hands, over the front fist (the value: his skin colors).
PROPS["pray"] = dict(hand=lambda pose, fist, neck, sipping: praying_hands(fist, pose["pray"]))


def pray_strip(c, strips):
    """`fighter_pray.png`: the praying drawings side by side."""
    p = looks.palette(c)
    heads = {face: looks.build_head(c, face) for face in ("normal", "shut", "hurt")}
    skin = (p["S"], p["s"], p["L"])
    frames = [body.draw_frame(dict(ps, pray=skin) if ps.get("pray") else ps, c, p, heads)
              for ps in PRAY_POSES]
    w, h = frames[0].size
    strip = Image.new("RGBA", (w * len(frames), h), (0, 0, 0, 0))
    for i, frame in enumerate(frames):
        strip.paste(frame, (i * w, 0))
    return strip


# --- The angel (his up special; docs/specs/characters/stig.md#look) ---------------------------------

ANGEL_FRAME = 128          # px square per drawing (drawn at 3/4 in the game)
ANGEL_DRAWINGS = 8
ANGEL_INK = (26, 28, 44)
ANGEL_PAPER = ((250, 247, 236), (226, 222, 210), (196, 192, 184))      # light, mid, shade
ANGEL_INSIDE = ((168, 168, 178), (128, 128, 142), (92, 92, 108))       # the inner side, hatched
ANGEL_GLOW = ((255, 248, 214), (255, 232, 160), (252, 206, 110))       # middle to rim
ANGEL_FLAME = ((150, 28, 18), (214, 52, 30), (242, 110, 36), (252, 178, 64))  # edge … core
# Each band: its axis (the normal of its circle), radius, which way its eyes slide.
ANGEL_BANDS = [((1.0, 0.03, 0.2), 38.0, 1), ((0.03, 1.0, 0.3), 39.0, -1),
               ((0.74, -0.62, 0.26), 36.5, 1), ((-0.74, -0.62, 0.26), 35.5, -1)]
ANGEL_BAND_HALF = 5.0      # half the band's width, px
ANGEL_EYES = 9             # eyes round each band
ANGEL_FLAMES = 24          # flame tongues round the glow


def _angel_flames(frame, t):
    """The glow and the ring of flame tongues behind the bands (RGBA image)."""
    import math
    n = ANGEL_FRAME
    img = Image.new("RGBA", (n, n), (0, 0, 0, 0))
    px = img.load()
    c = n / 2 - 0.5
    for y in range(n):
        for x in range(n):
            dx, dy = x - c, y - c
            r = math.hypot(dx, dy)
            a = math.atan2(dy, dx)
            # Flame tongues: the edge of the fire wobbles with the angle and flickers per drawing.
            # (Turned a little further out, so the tongues curl like the flames of a sun.)
            k = (a + max(r - 46, 0) * 0.014) / (2 * math.pi) * ANGEL_FLAMES
            tongue = abs((k % 1.0) - 0.5) * 2          # 1 between tongues, 0 at a tongue's middle
            i = int(k) % ANGEL_FLAMES
            flick = math.sin(i * 1.7 + t * 2 * math.pi * 2) * 2.5 + math.sin(i * 2.9) * 3
            edge = 48 + (1 - tongue) ** 1.7 * (12 + flick) - tongue * 2
            if r > edge:
                continue
            if r <= 44:
                g = ANGEL_GLOW[0] if r < 34 else ANGEL_GLOW[1] if r < 40 else ANGEL_GLOW[2]
                px[x, y] = g + (255,)
                continue
            depth = edge - r
            col = ANGEL_FLAME[0] if depth < 1.2 else ANGEL_FLAME[1] if depth < 5 else \
                ANGEL_FLAME[2] if r > 47 else ANGEL_FLAME[3]
            px[x, y] = col + (255,)
    return img


def _angel_eye(du, dh):
    """The color of an eye at (du along the band, dh across it) from its middle, or None."""
    ew, eh = 4.8, 3.1
    if abs(du) >= ew:
        return None
    half = eh * (1 - (du / ew) ** 2)
    if half <= 0 or abs(dh) > half + 0.6:
        return None
    if abs(dh) > half - 0.7:
        return ANGEL_INK
    if du * du + dh * dh <= 1.8 ** 2:
        if -0.9 <= du <= -0.1 and -1.3 <= dh <= -0.5:
            return (255, 255, 255)
        return ANGEL_INK if du * du + dh * dh <= 1.2 ** 2 else (70, 64, 84)
    return (255, 255, 255)


def _angel_bands(t):
    """The interlocking bands with their eyes, nearest point wins (RGBA image)."""
    import math
    import numpy as np
    n = ANGEL_FRAME
    c = n / 2 - 0.5
    depth = np.full((n, n), -1e9)
    label = np.full((n, n), -1)
    color = np.zeros((n, n, 3), dtype=np.uint8)
    light = np.array([-0.45, -0.6, 0.66])
    light /= np.linalg.norm(light)
    for b, (axis, radius, way) in enumerate(ANGEL_BANDS):
        nrm = np.array(axis, dtype=float)
        nrm /= np.linalg.norm(nrm)
        u = np.cross(nrm, [0.0, 0.0, 1.0])
        if np.linalg.norm(u) < 1e-6:
            u = np.array([1.0, 0.0, 0.0])
        u /= np.linalg.norm(u)
        v = np.cross(nrm, u)
        # The eyes slide one spacing round the band over the drawings (a seamless loop).
        shift = way * t * 2 * math.pi / ANGEL_EYES
        steps = int(2 * math.pi * radius * 3)
        for i in range(steps):
            th = 2 * math.pi * i / steps
            out = math.cos(th) * u + math.sin(th) * v
            for j in range(int(ANGEL_BAND_HALF * 2 * 3) + 1):
                h = -ANGEL_BAND_HALF + j / 3
                pt = radius * out + h * nrm
                x, y = int(round(c + pt[0])), int(round(c + pt[1]))
                if not (0 <= x < n and 0 <= y < n) or pt[2] <= depth[y, x]:
                    continue
                depth[y, x] = pt[2]
                outer = out[2] >= 0
                label[y, x] = b * 2 + (0 if outer else 1)
                lit = float(np.dot(out if outer else -out, light))
                if outer:
                    tone = ANGEL_PAPER[0] if lit > 0.35 else ANGEL_PAPER[1] if lit > -0.1 \
                        else ANGEL_PAPER[2]
                    k = (th - shift) / (2 * math.pi) * ANGEL_EYES
                    du = ((k + 0.5) % 1.0 - 0.5) * 2 * math.pi * radius / ANGEL_EYES
                    eye = _angel_eye(du, h)
                    color[y, x] = eye if eye is not None else tone
                else:
                    tone = 0 if lit > 0.3 else 1 if lit > -0.2 else 2
                    if (x + y) % 3 == 0:
                        tone = min(tone + 1, 2)
                    color[y, x] = ANGEL_INSIDE[tone]
    img = Image.new("RGBA", (n, n), (0, 0, 0, 0))
    px = img.load()
    for y in range(n):
        for x in range(n):
            if label[y, x] < 0:
                continue
            ink = False
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                xx, yy = x + dx, y + dy
                if not (0 <= xx < n and 0 <= yy < n) or label[yy, xx] < 0:
                    ink = True
                elif label[yy, xx] != label[y, x] and depth[yy, xx] < depth[y, x] - 1.2:
                    ink = True  # This band passes in front of what's next to it.
                elif label[yy, xx] // 2 == label[y, x] // 2 and label[yy, xx] != label[y, x] \
                        and label[y, x] % 2 == 0:
                    ink = True  # Where a band turns from its outside to its inside.
            px[x, y] = (ANGEL_INK if ink else tuple(int(v) for v in color[y, x])) + (255,)
    return img


def angel_image():
    """`angel.png`: the angel's drawings side by side (bands sliding, flames flickering)."""
    n = ANGEL_FRAME
    strip = Image.new("RGBA", (n * ANGEL_DRAWINGS, n), (0, 0, 0, 0))
    for f in range(ANGEL_DRAWINGS):
        t = f / ANGEL_DRAWINGS
        frame = _angel_flames(f, t)
        frame.alpha_composite(_angel_bands(t))
        strip.paste(frame, (f * n, 0))
    return strip


def applies(c):
    return c.get("cross_smash")


def animations(c):
    return dict(CROSS_SMASH_ANIMATIONS)


def extra_files(c, out, strips):
    burst_image().save(out / "burst.png")
    pray_strip(c, strips).save(out / "fighter_pray.png")
    angel_image().save(out / "angel.png")
