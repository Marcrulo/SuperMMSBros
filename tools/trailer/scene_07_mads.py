"""Scene 7 (0:36.77-0:48.87): NEWCOMER Mads (the Meta Knight reveal).

1. red sky: Mads's giant shadow drifts over MMS like an airship, the veterans tiny below
2. close on the top platform: the tip of his lollipop sign rises behind the edge
3. Mads climbs up onto the platform, glasses glint, swings the lollipop out - name card at the top
4. he leaps away up out of the frame; the platform is left empty
5. gameplay under the red sky (capture 4p_mms_mads: Mads, Casper, Michael, Nina)
6. empty red sky; a light twinkles (Stig is coming, scene 8)
7. close: Mads swings the lollipop across the camera
"""
import math

from PIL import Image

from common import (MAIN_TOP, TOP_TOP, StageCam, W, H, background, clamp, ease_in_out, ease_out, footage,
                    glow_dot, lerp, move_frame, move_length, name_card, paste_sprite, phase, scaled,
                    sprite_frame, white)
from scene_05_final_smash import red_sky
from scene_06_shadow import FIGHT, _shadow, shadow_mads

START, END = 36.77, 48.87

# shot starts (reference cuts at 38.07, 38.77, 41.4, 42.54, 47.14, 48.07)
T_DECK, T_RISE, T_LEAP, T_PLAY, T_SKY, T_SPIN = 1.3, 2.0, 4.63, 5.77, 10.37, 11.3
T_CARD = 3.4                    # the name card shows 3.4-4.5


def _airship(img: Image.Image, lt: float) -> None:
    cam = StageCam("mms", 250, 120, 1.5)
    cam.back(img)
    red_sky(img)
    floor = cam.to_screen(0, MAIN_TOP)[1]
    k = 19
    sh = _shadow(k).height
    # drifting over from the left, high, his feet hidden behind the stage
    cx = lerp(W * 0.35, W * 0.55, lt / T_DECK)
    shadow_mads(img, k, cx, floor + sh * 0.3, glint=0.0, clip_y=floor)
    for char, x, facing, _ in FIGHT:
        cam.fighter(img, sprite_frame(char, "idle", lt + x * 0.01, 7.5), x, MAIN_TOP, facing)
    cam.front(img)


def _deck_cam(lt: float) -> StageCam:
    return StageCam("mms", 240, 80, 4.2 + 0.1 * lt)


def _mads_on_deck(img: Image.Image, lt: float) -> None:
    """Shots 2-4 share the framing: the top platform close, from a little below."""
    cam = _deck_cam(lt)
    cam.back(img)
    red_sky(img)
    edge = cam.to_screen(0, TOP_TOP)[1]
    x = 240
    if lt < T_RISE:
        # the sign's tip rises behind the edge
        spr = sprite_frame("mads", "idle", 0)
        y = TOP_TOP + 26 - 10 * ease_out(phase(lt, T_DECK + 0.2, T_RISE))
        layer = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        cam.fighter(layer, spr, x, y, 1)
        img.alpha_composite(layer.crop((0, 0, W, int(edge))), (0, 0))
    elif lt < T_LEAP:
        lt2 = lt - T_RISE
        up = ease_out(phase(lt2, 0, 0.5))
        y = lerp(TOP_TOP + 16, TOP_TOP, up)
        swing_at = 0.95
        if lt2 >= swing_at:
            spr = move_frame("mads", "side_tilt", min(lt2 - swing_at, 0.17), slow=1.4)
        else:
            spr = sprite_frame("mads", "idle", lt2, 6)
        layer = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        cam.fighter(layer, spr, x, y, 1)
        img.alpha_composite(layer.crop((0, 0, W, int(edge) if up < 1 else H)), (0, 0))
        # glasses glint as he comes up
        if 0.5 < lt2 < 0.8:
            gx, gy = cam.to_screen(x + 2, y - 33)
            glow_dot(img, gx, gy, 60, (255, 250, 230), math.sin(phase(lt2, 0.5, 0.8) * math.pi))
        name_card(img, "Mads", phase(lt, T_CARD, T_CARD + 0.08) - phase(lt, 4.45, 4.55))
    else:
        lt2 = lt - T_LEAP
        if lt2 < 0.7:
            k = phase(lt2, 0.15, 0.6)
            y = TOP_TOP - 300 * k * k
            spr = sprite_frame("mads", "jump" if lt2 > 0.15 else "crouch", lt2, 10)
            cam.fighter(img, spr, x + 30 * k, y, 1)
    cam.front(img)


def _sky(img: Image.Image, lt: float) -> None:
    bg = background("mms", int(W * 2.6), int(H * 2.6))
    y = int(lerp(380, 430, lt))
    img.paste(bg.crop((1500, y, 1500 + W, y + H)))
    red_sky(img)
    twinkle = phase(lt, 0.3, 0.7)
    glow_dot(img, W * 0.55, H * 0.42, 10 + 50 * twinkle, (255, 250, 255), twinkle)


def _spin(img: Image.Image, lt: float) -> None:
    cam = StageCam("mms", 240, 80, 1.3)
    cam.back(img)
    red_sky(img)
    spr = move_frame("mads", "side_tilt", lt, slow=2.2)
    paste_sprite(img, spr, 17, W * 0.45 + 120 * lt, H + 180)


def draw(t: float, img: Image.Image) -> None:
    if t < T_DECK:
        _airship(img, t)
    elif t < T_PLAY:
        _mads_on_deck(img, t)
    elif t < T_SKY:
        lt = t - T_PLAY
        if lt < 2.3:
            footage(img, "4p_mms_mads", FOOT_A, lt, (960, 440, 1.3), (960, 460, 1.5), dur=2.3)
        else:
            footage(img, "4p_mms_mads", FOOT_B, lt - 2.3, (FOOT_B_X, 540, 1.6), (FOOT_B_X - 60, 500, 1.85), dur=2.3)
        red_sky(img)
    elif t < T_SPIN:
        _sky(img, t - T_SKY)
    else:
        _spin(img, t - T_SPIN)


# capture windows (seconds in 4p_mms_mads), picked from its contact sheet
FOOT_A, FOOT_B, FOOT_B_X = 15.5, 9.9, 1120
