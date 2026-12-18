"""Scene 3 (0:13.0-0:15.8): the original logo from the reference trailer, and then a wooden sign
painted "MMS" slams onto it over "SMASH"."""
import math
from functools import lru_cache

import cv2
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

from common import FPS, H, W, clamp, ease_out, font, phase
import ref_frames

START, END = 13.0, 15.8

KEY = 60                       # the frame the sign's place is measured on (15.0 s)
SIGN_CENTER = (590, 568)       # where the board's centre sits on the KEY frame (over "SMASH")
SIGN_ANGLE = -3.0              # degrees; the logo's baseline rises to the right
SLAM_AT, HIT_AT = 0.80, 0.95   # scene seconds: the sign flies in, and hits
SFX = [(HIT_AT, "fight/hit_heavy.wav", 4.0), (HIT_AT, "fight/land.wav", 2.0)]   # the sign's smack

BOARD_W, BOARD_H = 960, 280
PAD = 60


def _wood(w: int, h: int, seed: int) -> np.ndarray:
    rng = np.random.default_rng(seed)
    y = np.arange(h)[:, None]
    x = np.arange(w)[None, :]
    warp = 6 * np.sin(x / 140 + seed) + 3 * np.sin(x / 37 + 2 * seed)
    grain = np.sin((y + warp) / 3.1) * 0.5 + np.sin((y + warp * 1.7) / 9.0) * 0.5
    noise = rng.normal(0, 1, (h, w))
    noise = cv2.GaussianBlur(noise, (0, 0), sigmaX=18, sigmaY=0.8)
    v = 0.78 + 0.08 * grain + 0.10 * noise / (np.abs(noise).max() + 1e-6)
    base = np.array([178, 120, 68], float)
    return np.clip(base[None, None, :] * v[..., None], 0, 255)


@lru_cache(maxsize=1)
def sign() -> Image.Image:
    """The board, RGBA, with PAD transparent pixels around it."""
    im = Image.new("RGBA", (BOARD_W + 2 * PAD, BOARD_H + 2 * PAD), (0, 0, 0, 0))
    # two planks
    plank_h = BOARD_H // 2
    wood = np.zeros((BOARD_H, BOARD_W, 3))
    wood[:plank_h] = _wood(BOARD_W, plank_h, 3)
    wood[plank_h:] = _wood(BOARD_W, BOARD_H - plank_h, 8) * 0.95
    board = Image.fromarray(wood.astype(np.uint8)).convert("RGBA")
    d = ImageDraw.Draw(board)
    d.line([(0, plank_h), (BOARD_W, plank_h)], fill=(70, 40, 20, 255), width=5)       # the seam
    d.line([(0, plank_h + 3), (BOARD_W, plank_h + 3)], fill=(190, 135, 80, 255), width=2)
    d.rectangle([0, 0, BOARD_W - 1, BOARD_H - 1], outline=(60, 34, 16, 255), width=8)  # dark rim
    d.rectangle([8, 8, BOARD_W - 9, BOARD_H - 9], outline=(185, 128, 74, 255), width=3)
    # rounded, slightly chipped corners
    mask = Image.new("L", board.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, BOARD_W - 1, BOARD_H - 1], radius=18, fill=255)
    board.putalpha(mask)

    # red paint: MMS, brush font, with drips
    f = font("marker", 250)
    text = "MMS"
    paint = Image.new("L", board.size, 0)
    pd = ImageDraw.Draw(paint)
    bbox = pd.textbbox((0, 0), text, font=f)
    tx = (BOARD_W - (bbox[2] - bbox[0])) / 2 - bbox[0]
    ty = (BOARD_H - (bbox[3] - bbox[1])) / 2 - bbox[1] - 8
    pd.text((tx, ty), text, font=f, fill=255)
    arr = np.array(paint)
    rng = np.random.default_rng(5)
    cols = [c for c in range(arr.shape[1]) if arr[:, c].any()]
    for c in rng.choice(cols, 7, replace=False):
        bottom = int(np.nonzero(arr[:, c])[0].max())
        length = int(rng.uniform(18, 55))
        wdt = int(rng.uniform(7, 12))
        pd.line([(c, bottom - 6), (c, bottom + length)], fill=255, width=wdt)
        pd.ellipse([c - wdt * 0.7, bottom + length - wdt * 0.7, c + wdt * 0.7, bottom + length + wdt * 0.7], fill=255)
    paint = paint.filter(ImageFilter.GaussianBlur(0.8))
    red = Image.new("RGBA", board.size, (222, 34, 26, 255))
    shade = Image.new("RGBA", board.size, (120, 10, 10, 255))
    board.alpha_composite(Image.composite(shade, Image.new("RGBA", board.size, (0, 0, 0, 0)),
                                          paint.filter(ImageFilter.GaussianBlur(3)).point(lambda v: int(v * 0.6))),
                          (4, 6))
    board.alpha_composite(Image.composite(red, Image.new("RGBA", board.size, (0, 0, 0, 0)), paint))
    # a highlight on the wet paint
    hi = paint.filter(ImageFilter.GaussianBlur(2)).point(lambda v: int(v * 0.18))
    board.alpha_composite(Image.composite(Image.new("RGBA", board.size, (255, 200, 190, 255)),
                                          Image.new("RGBA", board.size, (0, 0, 0, 0)), hi), (-3, -4))

    # nails
    d = ImageDraw.Draw(board)
    for nx, ny in [(30, 30), (BOARD_W - 30, 30), (30, BOARD_H - 30), (BOARD_W - 30, BOARD_H - 30)]:
        d.ellipse([nx - 11, ny - 11, nx + 11, ny + 11], fill=(80, 80, 86, 255), outline=(30, 30, 34, 255), width=3)
        d.ellipse([nx - 5, ny - 6, nx + 1, ny], fill=(200, 200, 210, 255))

    # soft shadow under the board
    shadow = Image.new("RGBA", im.size, (0, 0, 0, 0))
    ImageDraw.Draw(shadow).rounded_rectangle([PAD + 10, PAD + 16, PAD + BOARD_W + 10, PAD + BOARD_H + 16],
                                             radius=20, fill=(0, 0, 0, 170))
    im.alpha_composite(shadow.filter(ImageFilter.GaussianBlur(16)))
    im.alpha_composite(board, (PAD, PAD))
    return im


@lru_cache(maxsize=1)
def _plate() -> tuple[np.ndarray, list]:
    fr = ref_frames.frames(START, END)
    clean = np.stack([ref_frames.remove_watermark(f) for f in fr])
    return clean, ref_frames.track(fr, KEY, 10)


def _affine(scale: float, angle_deg: float, center: tuple[float, float]) -> np.ndarray:
    """Sign-local -> KEY-frame coordinates: the board centred on `center`, rotated and scaled."""
    sw, sh = sign().size
    a = math.radians(angle_deg)
    c, s = math.cos(a) * scale, math.sin(a) * scale
    cx, cy = sw / 2, sh / 2
    return np.array([[c, -s, center[0] - (c * cx - s * cy)], [s, c, center[1] - (s * cx + c * cy)], [0, 0, 1]])


def draw(t: float, img: Image.Image) -> None:
    frames, tracks = _plate()
    i = min(int(round(t * FPS)), len(frames) - 1)
    hit = t - HIT_AT
    shake = (0.0, 0.0)
    if 0 <= hit < 0.35:                                       # camera shake on the hit
        amp = 14 * (1 - hit / 0.35) ** 2
        shake = (amp * math.sin(hit * 95), amp * math.cos(hit * 73))
    frame = frames[i]
    M_logo = tracks[i]
    if t >= SLAM_AT and M_logo is not None:
        # fly in from in front of the camera: big and see-through -> lands with a wobble
        p = phase(t, SLAM_AT, HIT_AT)
        scale = 1.0 + 1.6 * (1 - p) ** 2
        wob = 0.0
        if hit >= 0:
            wob = 3.2 * math.exp(-6 * hit) * math.sin(hit * 30)
            scale = 1.0 + 0.035 * math.exp(-9 * hit) * math.cos(hit * 40)
        A = np.vstack([M_logo, [0, 0, 1]]) @ _affine(scale, SIGN_ANGLE + wob, SIGN_CENTER)
        s_rgba = np.array(sign())
        warped = cv2.warpAffine(s_rgba, A[:2], (W, H), flags=cv2.INTER_LINEAR, borderMode=cv2.BORDER_CONSTANT,
                                borderValue=(0, 0, 0, 0))
        alpha = warped[..., 3:4].astype(np.float32) / 255 * clamp(p * 1.6)
        frame = (frame.astype(np.float32) * (1 - alpha) + warped[..., :3].astype(np.float32) * alpha).astype(np.uint8)
        if hit >= 0:
            frame = _dust(frame, A, hit)
    out = Image.fromarray(frame).convert("RGBA")
    if shake != (0.0, 0.0):
        out = out.transform(out.size, Image.AFFINE, (1, 0, shake[0], 0, 1, shake[1]), resample=Image.BILINEAR)
    img.paste(out)


_rng = np.random.default_rng(11)
PUFFS = [(_rng.uniform(0.05, 0.95), _rng.choice([0, 1]), _rng.uniform(-1, 1), _rng.uniform(30, 70)) for _ in range(16)]


def _dust(frame: np.ndarray, A: np.ndarray, hit: float) -> np.ndarray:
    """Puffs of dust squeezed out along the board's top and bottom edges on impact."""
    if hit > 0.8:
        return frame
    layer = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    for u, edge, drift, size in PUFFS:
        lx = PAD + u * BOARD_W
        ly = PAD + (BOARD_H if edge else 0)
        x, y, _ = A @ np.array([lx, ly, 1])
        k = ease_out(clamp(hit / 0.8))
        r = size * (0.5 + 1.2 * k)
        x += drift * 90 * k
        y += (60 if edge else -60) * k
        a = int(150 * (1 - k))
        d.ellipse([x - r, y - r * 0.7, x + r, y + r * 0.7], fill=(205, 180, 150, a))
    layer = layer.filter(ImageFilter.GaussianBlur(10))
    base = Image.fromarray(frame).convert("RGBA")
    base.alpha_composite(layer)
    return np.array(base.convert("RGB"))
