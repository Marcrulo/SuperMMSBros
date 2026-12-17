"""Scene 12 (0:94.04-0:99.7): the belly flop's cloud rises over the dark horizon, a flash, and the logo
again - the reference's final logo shot, with scene 3's "MMS" sign tracked onto it - then black.
"""
import math
from functools import lru_cache

import cv2
import numpy as np
from PIL import Image

import ref_frames
import scene_03_logo as s3
from common import FPS, W, H, background, clamp, glow_dot, lerp, phase, white

START, END = 94.04, 99.7

T_LOGO = 2.86          # the logo flashes in (reference 96.9)
T_BLACK = 5.63         # black (reference 99.67)


def _cloud(img: Image.Image, lt: float) -> None:
    bg = background("slot_sunset", W, H)
    r, g, b, a = bg.split()
    night = Image.merge("RGBA", (r.point(lambda v: int(v * 0.16)), g.point(lambda v: int(v * 0.15)),
                                 b.point(lambda v: int(v * 0.24)), a))
    img.paste(night)
    # a mushroom cloud rising far away behind the castle, glowing from inside
    cx, base = W * 0.52, H * 0.62
    grow = phase(lt, 0.0, 2.4)
    top = lerp(base, H * 0.2, 1 - (1 - grow) ** 2)
    for i in range(14):                                   # the stem
        y = lerp(base, top + 40, i / 13)
        glow_dot(img, cx + 6 * math.sin(i + lt * 3), y, 26 + 6 * (i % 2), (230, 150, 70), 0.55)
    cap_w = 60 + 220 * grow
    for i in range(9):                                     # the cap
        a = i / 8 * math.pi
        glow_dot(img, cx + cap_w * math.cos(a) * 0.9, top - 30 * math.sin(a) + 10, 40 + 30 * grow,
                 (255, 190, 100), 0.6)
    glow_dot(img, cx, top, cap_w * 0.6, (255, 230, 160), 0.5)
    white(img, phase(lt, T_LOGO - 0.25, T_LOGO))


@lru_cache(maxsize=None)
def _plate() -> tuple[np.ndarray, list]:
    """The reference's final logo frames (watermark removed), each with the transform from scene 3's
    key frame - so the sign lands where it sat in scene 3."""
    fr = ref_frames.frames(START + T_LOGO, START + T_BLACK)
    key = ref_frames.frames(s3.START, s3.END)[s3.KEY]
    both = np.concatenate([key[None], fr])
    tr = ref_frames.track(both, 0, 1)[1:]
    clean = np.stack([ref_frames.remove_watermark(f) for f in fr])
    return clean, tr


def _logo(img: Image.Image, lt: float) -> None:
    frames, tracks = _plate()
    i = min(int(round(lt * FPS)), len(frames) - 1)
    frame = frames[i]
    M = tracks[i]
    if M is not None:
        A = np.vstack([M, [0, 0, 1]]) @ s3._affine(1.0, s3.SIGN_ANGLE, s3.SIGN_CENTER)
        warped = cv2.warpAffine(np.array(s3.sign()), A[:2], (W, H), flags=cv2.INTER_LINEAR,
                                borderMode=cv2.BORDER_CONSTANT, borderValue=(0, 0, 0, 0))
        alpha = warped[..., 3:4].astype(np.float32) / 255
        frame = (frame.astype(np.float32) * (1 - alpha) + warped[..., :3].astype(np.float32) * alpha).astype(np.uint8)
    img.paste(Image.fromarray(frame).convert("RGBA"))
    white(img, 1 - phase(lt, 0, 0.3))


def draw(t: float, img: Image.Image) -> None:
    if t < T_LOGO:
        _cloud(img, t)
    elif t < T_BLACK:
        _logo(img, t - T_LOGO)
    # after T_BLACK: black (the canvas starts black)
