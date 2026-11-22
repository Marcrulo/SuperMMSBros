"""Pia's own drawings for the 64 px sprite generator (docs/specs/characters/pia.md#look).

Loaded by tools/gen_fighter_sprites64.py; the hooks at the bottom say which looks use it."""
from sprites import body  # noqa: F401
from sprites.body import *  # noqa: F401,F403  (the shared body, poses, drawing)
from sprites.weapons import *  # noqa: F401,F403


# --- Pia's belly flop (docs/specs/art-guide.md#pias-belly-flop) ----------------------------------

# Posed upright with `flat=True`: the body (no head) is turned a quarter turn forward (belly down,
# shoulders toward the facing side) and set on the floor row, and the head is put back on upright
# at the front, looking ahead, its chin `chin` px above the floor. Upright "up" becomes forward and
# upright forward becomes down, so arms swung down and back flail up behind her, and knees bent
# back kick the feet up.
FLAT_LEGS = dict(ft=-0.25, fk=1.5, bt=-0.45, bk=1.3)
FLAIL = dict(fa=-1.1, fe=-0.6, ba=-1.4, be=-0.5)
SPLAYED = dict(fa=0.35, fe=0.2, ba=0.15, be=0.2)
# The flop on landing (her down_special strip).
BELLY_FLOP = [
        pose(flat=True, squash=True, face="shut", **FLAIL, ft=-0.1, fk=0.9, bt=-0.2, bk=0.8),
        pose(flat=True, **SPLAYED, ft=-0.15, fk=0.5, bt=-0.3, bk=0.4),
        pose(flat=True, **SPLAYED, ft=-0.15, fk=0.3, bt=-0.3, bk=0.2),
        pose(crouch=5, lean=3, ft=1.5, fk=2.5, bt=1.1, bk=2.3, fa=1.2, fe=0.2, ba=1.0, be=0.2),
        pose(crouch=2, lean=1, ft=0.6, fk=1.1, bt=0.3, bk=0.9, fa=0.5, ba=-0.2)]
BELLY_FLOP_ANIMATIONS = {
    "down_special_dive": [pose(flat=True, chin=2, **FLAIL, **FLAT_LEGS)],
    "down_special": BELLY_FLOP,
}
HEAD_OVERLAP = 3       # px of the head over the turned shoulders
DUST = ((230, 220, 200), (186, 174, 156))   # pale dust, shade
DUST_SIZE = (40, 20)


def flat(body, head, squash=False, chin=0):
    """A flat drawing: `body` (drawn upright without a head) turned a quarter turn clockwise (a
    lossless pixel move) and set on the floor row, `head` (drawn alone) upright at its front, its
    chin `chin` px up; centred. `squash` drops the body's top row (flattened on impact)."""
    w, h = body.size
    turned = body.transpose(Image.ROTATE_270)
    body = turned.crop(turned.getbbox())
    if squash:
        body = body.resize((body.size[0], body.size[1] - 1), Image.NEAREST)
    head = head.crop(head.getbbox())
    width = body.size[0] + head.size[0] - HEAD_OVERLAP
    x0 = w // 2 - width // 2
    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    out.alpha_composite(body, (x0, h - body.size[1]))
    out.alpha_composite(head, (x0 + body.size[0] - HEAD_OVERLAP, h - chin - head.size[1]))
    return out


def dust_image():
    """Pia's flop dust, for one side (the game mirrors it for the other): 4 drawings of puffs
    rolling out along the floor and up, growing, then breaking up."""
    (w, h), n = DUST_SIZE, 4
    out = Image.new("RGBA", (w * n, h), (0, 0, 0, 0))
    px = out.load()
    # Per drawing: puffs as (x, radius) sitting on the floor; the last drawing breaks up.
    puffs = [[(3, 3), (8, 2.5)],
             [(5, 4.5), (12, 4), (18, 3)],
             [(8, 5.5), (17, 5), (26, 4), (33, 2.5)],
             [(12, 5), (22, 4.5), (31, 3.5), (37, 2)]]
    for i, row in enumerate(puffs):
        for x in range(w):
            for y in range(h):
                cx, cy = x + 0.5, y + 0.5
                for (pxx, r) in row:
                    py = h - r * 0.9           # resting on the floor
                    d = math.hypot(cx - pxx, (cy - py) * 1.15)
                    if d <= r:
                        if i == 3 and (x + y) % 2:
                            break              # fading
                        shade = (cx - pxx) + (cy - py) > r * 0.6
                        px[i * w + x, y] = (DUST[1] if shade else DUST[0]) + (255,)
                        break
    return out


# --- Pia's cake and flag (docs/specs/characters/pia.md#pias-specials) --------------------------------

SPONGE = ((246, 214, 120), (214, 176, 84))
CREAM = (250, 248, 240)
ICING = ((246, 150, 186), (214, 112, 152))
BERRY = (214, 40, 52)
# The slice, side on (7 wide): icing, cream, sponge, cream, sponge; B = strawberry on top.
CAKE_ROWS = ["..BB...",
             "IIIIIII",
             "CCCCCCC",
             "SSSSSSS",
             "CCCCCCC",
             "SSSSSSs"]
BITE_FIST = (7, 2)     # the fist at her chin for a bite, from the neck point


def cake_slice(fist, neck, look):
    """Pia's slice of cake on her front fist: "low" at her chest, "bitten" with a bite out of its
    front corner, "bite" held up at her mouth."""
    fx, fy = round(fist[0]), round(fist[1])
    x0, y0 = fx - 3, fy - 6
    colors = {"B": BERRY, "I": ICING[0], "C": CREAM, "S": SPONGE[0], "s": SPONGE[1]}
    out = {}
    for y, row in enumerate(CAKE_ROWS):
        for x, ch in enumerate(row):
            if ch == ".":
                continue
            if look == "bitten" and x >= 5 and y <= 3:
                continue                      # the bite out of its front corner
            color = colors[ch]
            if ch == "S" and x == 6:
                color = SPONGE[1]
            if ch == "I" and x == 6:
                color = ICING[1]
            out[(x0 + x, y0 + y)] = color
    return out


FLAG_FRAME = 32
FLAG_COLORS = [(24, 24, 28), (214, 32, 40), (250, 204, 40)]   # black, red, gold


def flag_image():
    """The German flag thrown on its own (no pole), flying right: 16x9 cloth in black, red and
    gold stripes, rippling (each column shifted by a wave that moves along it); 3 drawings of
    32x32."""
    n = FLAG_FRAME
    w, top = 16, 11
    x0 = (n - w) // 2
    out = Image.new("RGBA", (n * 3, n), (0, 0, 0, 0))
    for i in range(3):
        f = Frame()
        px = {}
        for x in range(w):
            dy = round(1.2 * math.sin(x * 0.6 - i * 2.1))
            for stripe, color in enumerate(FLAG_COLORS):
                for k in range(3):
                    shade = (x - 2 * i) % 6 == 0
                    px[(x0 + x, top + stripe * 3 + k + dy)] = \
                        looks.scale(color, 0.82) if shade and stripe else color
        f.part(px)
        frame = Image.new("RGBA", (n, n), (0, 0, 0, 0))
        for (x, y), color in f.px.items():
            if 0 <= x < n and 0 <= y < n:
                frame.putpixel((x, y), color + (255,))
        out.paste(frame, (i * n, 0))
    return out


CAKE_LOW = dict(fa=0.55, fe=1.9)
CAKE_ANIMATIONS = {
    "neutral_special": [pose(cake="low", **CAKE_LOW),
                        pose(cake="bite", face="shut", head_dy=-1, fa=0.35, fe=2.5),
                        pose(cake="bitten", bob=1, **CAKE_LOW),
                        pose(face="shut", head_dy=-1, fa=0.3, fe=1.4, ba=-0.3)],
}


# --- Pia's Leverkusen banner (docs/specs/characters/pia.md#pias-specials) ----------------------

BANNER_RED = ((214, 32, 40), (168, 20, 28))   # cloth, shade
BANNER_WHITE = (250, 250, 246)
BANNER_BLACK = (24, 24, 28)
SCARF_H = 9          # black edge, 7 red rows with the letters, black edge
SCARF_OVER = 4       # how far the scarf goes past each fist
FRINGE = 3           # the fringe hanging from each end
HAND_GAP = 2         # rows between the fist point and the scarf's edge (the fists show)
# "BAYER", 3x5 letters with 1 px between them.
BAYER = ["### ### # # ### ## ",
         "# # # # # # #   # #",
         "##  ### ### ##  ## ",
         "# # # #  #  #   # #",
         "### # #  #  ### # #"]


def scarf(front, back, held_high):
    """Her Bayer Leverkusen fan scarf, stretched between her two fists: red with black edges and
    "BAYER" in white, its ends black with a fringe hanging down. `held_high`: held above her head,
    the fists under its bottom edge; else held at her chest, hanging below the fists."""
    left, right = sorted((round(front[0]), round(back[0])))
    fy = round(max(front[1], back[1])) if held_high else round(min(front[1], back[1]))
    x0, x1 = left - SCARF_OVER, right + SCARF_OVER
    top = fy - SCARF_H - HAND_GAP if held_high else fy + HAND_GAP
    letters = [row[::-1] for row in BAYER] if body.MIRROR_TEXT else BAYER
    lx = (x0 + x1 + 1 - len(BAYER[0])) // 2
    out = {}
    for x in range(x0, x1 + 1):
        end = x - x0 < 2 or x1 - x < 2
        for k in range(SCARF_H):
            y = top + k
            row, col = k - 2, x - lx
            if end or k in (0, SCARF_H - 1):
                color = BANNER_BLACK
            elif 0 <= row < len(letters) and 0 <= col < len(letters[0]) and letters[row][col] == "#":
                color = BANNER_WHITE
            else:
                color = BANNER_RED[1] if k == SCARF_H - 2 else BANNER_RED[0]
            out[(x, y)] = color
    for x in (x0, x0 + 2, x1 - 2, x1):
        for k in range(FRINGE):
            out[(x, top + SCARF_H + k)] = BANNER_RED[0] if k % 2 == 0 else BANNER_BLACK
    return out


# Raising (and lowering): held at her chest. Held high: both arms up in a V, the scarf over her
# head; the second drawing pumps it higher (arms straighter), eyes shut, beaming.
BANNER_HALF = dict(fa=1.5, fe=0.3, ba=-1.5, be=-0.3)
BANNER_UP = dict(fa=2.6, fe=-0.5, ba=-2.6, be=0.5)
BANNER_PUMP = dict(fa=2.75, fe=-0.35, ba=-2.75, be=0.35)
BANNER = [pose(banner=0, **BANNER_HALF),
          pose(banner=1, **BANNER_UP),
          pose(banner=2, face="shut", head_dy=-1, bob=-1, **BANNER_PUMP),
          pose(banner=0, **BANNER_HALF)]


def banner_strip(c, left=False):
    """The banner drawings side by side; `left` = the facing-left strip, already mirrored, with
    the letters kept readable."""
    p = looks.palette(c)
    heads = {face: looks.build_head(c, face) for face in ("normal", "shut", "hurt")}
    body.MIRROR_TEXT = left
    try:
        frames = [draw_frame(ps, c, p, heads) for ps in BANNER]
    finally:
        body.MIRROR_TEXT = False
    w, h = frames[0].size
    strip = Image.new("RGBA", (w * len(frames), h), (0, 0, 0, 0))
    for i, frame in enumerate(frames):
        strip.paste(frame.transpose(Image.FLIP_LEFT_RIGHT) if left else frame, (i * w, 0))
    return strip


# --- Pia puffed up like a balloon (docs/specs/characters/pia.md#look) ------------------------------

# Her short legs sticking out under the balloon, splayed (wider when fully round); her arms where
# they are in her `fall` drawing (from the same shoulders, at the same angles), so only her body
# changes: the front arm over the balloon, the back one behind it.
PUFF_ARMS = dict(fa=1.8, fe=0.5, ba=-1.8, be=-0.5)
PUFF_LEGS = dict(ft=0.6, fk=0.3, bt=-0.6, bk=0.3)
PUFF_WIDE = dict(ft=0.8, fk=0.2, bt=-0.8, bk=0.2)
# Inflating, fully round, deflating: the balloon's radius (px).
PUFF = [pose(puff=10, face="shut", **PUFF_ARMS, **PUFF_LEGS),
        pose(puff=13, face="shut", **PUFF_ARMS, **PUFF_WIDE),
        pose(puff=10, **PUFF_ARMS, **PUFF_LEGS)]
PUFF_BODY_R = 7.5      # her usual body's half width: the balloon's radius over this = how much it grew
PUFF_ARM_RISE = 0.5     # the arms follow the balloon all the way out, but only this much of the way up
PUFF_NECK = 4          # the neck this far below the balloon's top
# Her cheeks blown out (head grid rows, columns): the front one bulges past her face, the back one
# out from under her hair; blushing.
PUFF_CHEEKS = [(10, 28, "SS"), (11, 28, "SSS"), (12, 28, "SSS"), (13, 28, "SS"),
               (11, 27, "UU"), (12, 27, "UU"),
               (11, 10, "sS"), (12, 10, "sS")]


def balloon(cx, cy, r, p):
    """The balloon body: her shirt's purple, shaded at the bottom and back, lit at the top front."""
    out = {}
    for (x, y) in disc(cx, cy, r):
        dx, dy = (x + 0.5 - cx) / r, (y + 0.5 - cy) / r
        lit = dx * 0.6 - dy * 0.8          # toward the top front
        out[(x, y)] = p["h"] if lit < -0.45 else p["K"] if lit > 0.55 else p["H"]
    return out


def puff_arm(root, upper, elbow, p, dim):
    """An arm as draw_frame draws it: from `root`, upper arm at `upper`, bent by `elbow`."""
    e = add(root, down(upper), ARM[0])
    hand = add(e, down(upper + elbow), ARM[1])
    colors = (p["h"], looks.scale(p["h"], 0.8), p["H"]) if dim else (p["H"], p["h"], p["K"])
    part = limb([root, e, hand], ARM_W, colors)
    part.update(fist(hand, p, dim=dim))
    return part


def draw_puff(ps, c, p, heads):
    """A `puff` pose: her legs, the balloon over her body (its bottom at her hips), her arms in her
    fall drawing's angles, her head on top with puffed cheeks. Each limb moves with the spot of her
    body it comes out of (shoulder, hip), pushed out from her body's middle as much as the balloon
    is bigger than her body."""
    r = ps["puff"]
    hip = round(GROUND - 2 * LEG)
    top = hip - TORSO_LEN    # her shoulders, as in draw_frame
    cx, cy = CENTER_X + 0.5, hip + 1 - r
    body_mid = (CENTER_X + 0.5, (top + hip) / 2)
    grow = r / PUFF_BODY_R

    def moved(at, spot, rise=1.0):
        """`at` moved as far as `spot` (a point on her usual body) moves out to the balloon (only
        `rise` of the way up or down)."""
        sx = cx + (spot[0] - body_mid[0]) * grow
        sy = cy + (spot[1] - body_mid[1]) * grow
        return (at[0] + sx - spot[0], at[1] + (sy - spot[1]) * rise)

    f = Frame()
    dim = lambda color: looks.scale(color, 0.8)
    for x, thigh, knee, colors, back in (
            (CENTER_X - 3, ps["bt"], ps["bk"], (dim(p["D"]), dim(p["d"]), p["D"]), True),
            (CENTER_X + 3.5, ps["ft"], ps["fk"], (p["D"], p["d"], looks.scale(p["D"], 1.15)), False)):
        root = moved((x, hip + 1), (x, hip + 1))
        knee_at = add(root, down(thigh), LEG)
        foot = add(knee_at, down(thigh - knee), LEG)
        leg = limb([root, knee_at, foot], LEG_W, colors)
        leg.update(shoe(foot, p, dim=back))
        f.part(leg)
    shoulder_y = top + 3
    f.part(puff_arm(moved((CENTER_X + 5, top + 2), (CENTER_X - PUFF_BODY_R, shoulder_y), PUFF_ARM_RISE),
                    ps["ba"], ps["be"], p, True))
    f.part(balloon(cx, cy, r, p))
    f.part(puff_arm(moved((CENTER_X - 1, top + 3), (CENTER_X + PUFF_BODY_R, shoulder_y), PUFF_ARM_RISE),
                    ps["fa"], ps["fe"], p, False))
    behind, front = heads[ps.get("face", "normal")]
    cells = dict(front)
    looks.paint(cells, PUFF_CHEEKS)
    pal = dict(p, U=c.get("blush", p["s"]))
    neck = (round(CENTER_X) + 2, round(cy - r) + PUFF_NECK)
    if behind:
        f.part(head_pixels(c, pal, behind, neck))
    f.part(head_pixels(c, pal, cells, neck))
    return f.image(c.get("canvas", (FRAME, FRAME)))


def puff_strip(c):
    p = looks.palette(c)
    heads = {face: looks.build_head(c, face) for face in ("normal", "shut", "hurt")}
    frames = [draw_puff(ps, c, p, heads) for ps in PUFF]
    w, h = frames[0].size
    strip = Image.new("RGBA", (w * len(frames), h), (0, 0, 0, 0))
    for i, frame in enumerate(frames):
        strip.paste(frame, (i * w, 0))
    return strip


def draw_flat(ps, c, p, heads):
    """A `flat` pose (her belly flop): the body turned to lie on its belly, the head put back on
    upright."""
    turned = draw_frame(dict(ps, headless=True), c, p, heads)
    head = draw_frame(dict(ps, head_only=True), c, p, heads)
    return flat(turned, head, ps.get("squash", False), ps.get("chin", 0))


DRAWERS["flat"] = draw_flat
# Her slice of cake, in her front fist (at her mouth for a bite).
PROPS["cake"] = dict(
    to_mouth=lambda value: value == "bite",
    hand=lambda pose, fist, neck, sipping: cake_slice(fist, neck, pose["cake"]))


# Her scarf, between her two fists.
PROPS["banner"] = dict(hand=lambda pose, fist, neck, sipping:
                       scarf(fist, body.HANDS[0]["back"], pose["banner"] > 0))


def applies(c):
    return c.get("belly_flop") or c.get("cake") or c.get("flag") or c.get("banner") \
        or c.get("balloon")


def animations(c):
    own = {}
    if c.get("belly_flop"):
        own.update(BELLY_FLOP_ANIMATIONS)
    if c.get("cake"):
        own.update(CAKE_ANIMATIONS)
    return own


def extra_files(c, out, strips):
    if c.get("belly_flop"):
        dust_image().save(out / "dust.png")
    if c.get("flag"):
        flag_image().save(out / "projectile.png")
    if c.get("banner"):
        banner_strip(c).save(out / "fighter_banner.png")
        banner_strip(c, left=True).save(out / "fighter_banner_left.png")
    if c.get("balloon"):
        puff_strip(c).save(out / "fighter_puff.png")
