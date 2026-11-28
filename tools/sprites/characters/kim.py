"""Kim's own drawings for the 64 px sprite generator (docs/specs/characters/kim.md#look).

His tools are drawn by the game, in his front fist; these poses give his tool normals a real arm
swing to carry them: the hammer (jab) and the axe (side tilt, and the forward air) are raised
behind his head and swung down in front. Loaded by tools/gen_fighter_sprites64.py; the hooks at
the bottom say which looks use it."""
from sprites import body  # noqa: F401
from sprites.body import *  # noqa: F401,F403  (the shared body, poses, drawing)

# The front arm in each of the five attack drawings (upper arm, elbow, reach, lean); the legs
# are the stance's own.
HAMMER_ARMS = [dict(lean=-1, fa=2.5, fe=0.3, ba=0.3),                # raised up in front
               dict(lean=-2, fa=-2.6, fe=-0.3, ba=0.5),              # cocked behind his head
               dict(lean=2, fa=1.25, fe=0.2, reach=0.8, ba=-0.6),    # the blow, out in front
               dict(lean=1, fa=0.8, fe=0.4, ba=-0.4),                # follow-through, lower
               dict(lean=0, fa=0.5, fe=0.8)]                         # back to the hold
AXE_ARMS = [dict(lean=-1, fa=2.6, fe=0.3, ba=0.4),                   # lifting the axe
            dict(lean=-2, fa=-2.75, fe=-0.3, ba=0.6),                # high behind his head
            dict(lean=3, fa=1.15, fe=0.15, reach=1.2, ba=-0.7),      # the chop, down in front
            dict(lean=2, fa=0.6, fe=0.3, reach=0.4, ba=-0.5),        # buried low
            dict(lean=0, fa=0.4, fe=0.6)]                            # back to the hold
# Stances: the default attack's legs on the ground, the air legs for the forward air.
GROUND_LEGS = [dict(ft=0.2, bt=-0.2), dict(ft=0.3, bt=-0.3),
               dict(ft=0.45, fk=0.2, bt=-0.4, bk=0.2), dict(ft=0.3, bt=-0.3),
               dict(ft=0.15, bt=-0.15)]
CHOP_LEGS = [dict(ft=0.2, bt=-0.2), dict(ft=0.3, fk=0.3, bt=-0.3),
             dict(crouch=1, ft=0.6, fk=0.5, bt=-0.5, bk=0.3), dict(crouch=1, ft=0.5, fk=0.4, bt=-0.4, bk=0.2),
             dict(ft=0.2, bt=-0.2)]


def _strip(arms, legs, stance=pose):
    return [stance(**{**leg, **arm}) for arm, leg in zip(arms, legs)]


TOOL_ANIMATIONS = {
    "jab": _strip(HAMMER_ARMS, GROUND_LEGS),
    "side_tilt": _strip(AXE_ARMS, CHOP_LEGS),
    "forward_air": _strip(AXE_ARMS, [{}] * 5, air_pose),
}


def applies(c):
    return c.get("tool_swings")


def animations(c):
    return dict(TOOL_ANIMATIONS)
