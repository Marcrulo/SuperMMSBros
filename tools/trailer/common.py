"""Shared helpers for the trailer scenes.

Each scene is a module `scene_NN_<name>.py` with START, END (seconds in the reference audio) and a
`draw(t, img)` function that paints frame time `t` (seconds from the scene start) onto a 1920x1080
RGBA image. `render(module)` writes out/<scene>.mp4 with the matching slice of the reference audio,
and out/<scene>_compare.mp4 with the reference video beside it.
"""
from __future__ import annotations

import math
import subprocess
from functools import lru_cache
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parents[2]
GAME = ROOT / "super-mms-bros"
ASSETS = GAME / "assets"
OUT = Path(__file__).resolve().parent / "out"
REF = Path.home() / "Downloads/youtube/Super Smash Bros. Brawl Nintendo Wii Trailer - E3 Trailer [PbetJKOQB7k].mp4"

W, H, FPS = 1920, 1080, 30

SLOTS = {
    "pia": "01", "gitte": "02", "trine": "03", "nina": "04", "michael": "05", "henrik": "06",
    "stig": "07", "casper": "08", "kim": "09", "mette": "10", "mads": "11", "sjippepigen": "12",
    "fidusen": "13", "magnus": "14",
}


# ---------- easing / timing ----------

def clamp(x: float, a: float = 0.0, b: float = 1.0) -> float:
    return max(a, min(b, x))


def phase(t: float, t0: float, t1: float) -> float:
    """0 before t0, 1 after t1, linear between."""
    return clamp((t - t0) / (t1 - t0)) if t1 > t0 else float(t >= t1)


def ease_out(x: float) -> float:
    return 1 - (1 - x) ** 3


def ease_in_out(x: float) -> float:
    return 3 * x * x - 2 * x * x * x


def lerp(a: float, b: float, x: float) -> float:
    return a + (b - a) * x


# ---------- art ----------

# Drawings per strip, as in fighter/fighter_visuals.gd ANIMATIONS (frames aren't always square).
DRAWINGS = {
    "idle": 4, "run": 6, "crouch": 2, "jump": 2, "fall": 2, "helpless": 2, "shield": 1, "dizzy": 2,
    "hurt": 2, "spot_dodge": 3, "roll": 4, "air_dodge": 2, "ledge": 2, "ledge_climb": 3, "jab": 5,
    "down_tilt": 5, "up_tilt": 5, "side_tilt": 5, "neutral_air": 5, "forward_air": 5, "back_air": 5,
    "up_air": 5, "down_air": 5, "neutral_special_charge": 2, "neutral_special": 4,
    "down_special_dive": 1, "down_special": 5, "side_special": 4, "up_special": 3,
}


@lru_cache(maxsize=None)
def anim(char: str, name: str, drawings: int = 0) -> tuple[Image.Image, ...]:
    """The frames of a fighter animation, all cropped to the same box (the union of what's drawn).
    `drawings`: how many drawings the strip holds (default: the standard count for that name)."""
    sheet = Image.open(ASSETS / f"fighters/slot_{SLOTS[char]}/fighter_{name}.png").convert("RGBA")
    n = drawings or DRAWINGS[name]
    fw, size = sheet.width // n, sheet.height
    frames = [sheet.crop((i * fw, 0, (i + 1) * fw, size)) for i in range(n)]
    box = None
    for f in frames:
        b = f.getbbox()
        if b:
            box = b if box is None else (min(box[0], b[0]), min(box[1], b[1]), max(box[2], b[2]), max(box[3], b[3]))
    return tuple(f.crop(box) for f in frames)


@lru_cache(maxsize=None)
def frame_size(char: str) -> int:
    return Image.open(ASSETS / f"fighters/slot_{SLOTS[char]}/fighter_idle.png").height


_scaled_cache: dict = {}


def scaled(img: Image.Image, k: int, flip: bool = False) -> Image.Image:
    """img enlarged k times without smoothing (cached; the cache keeps img alive, so ids stay unique)."""
    key = (id(img), k, flip)
    hit = _scaled_cache.get(key)
    if hit is None:
        out = img.resize((img.width * k, img.height * k), Image.NEAREST)
        hit = (img, out.transpose(Image.FLIP_LEFT_RIGHT) if flip else out)
        _scaled_cache[key] = hit
    return hit[1]


def sprite_frame(char: str, name: str, t: float, fps: float = 12, loop: bool = True) -> Image.Image:
    frames = anim(char, name)
    i = int(t * fps)
    i = i % len(frames) if loop else min(i, len(frames) - 1)
    return frames[i]


def paste_sprite(img: Image.Image, spr: Image.Image, k: int, cx: float, bottom: float, flip: bool = False,
                 alpha: float = 1.0) -> None:
    """Paste a sprite scaled by k, its bottom-centre at (cx, bottom)."""
    s = scaled(spr, k, flip)
    if alpha < 1:
        s = s.copy()
        s.putalpha(s.getchannel("A").point(lambda v: int(v * alpha)))
    img.alpha_composite(s, (int(round(cx - s.width / 2)), int(round(bottom - s.height))))


@lru_cache(maxsize=None)
def portrait(char: str) -> Image.Image:
    return Image.open(ASSETS / f"fighters/portraits/cutouts/slot_{SLOTS[char]}.png").convert("RGBA")


@lru_cache(maxsize=None)
def background(name: str, w: int = W, h: int = H) -> Image.Image:
    """A stage backdrop (mms, fc, slot_sunset, cafe_station, lindevej, cafe_slotsbio), scaled to cover w x h."""
    im = Image.open(ASSETS / f"stage/backgrounds/{name}.png").convert("RGBA")
    k = max(w / im.width, h / im.height)
    return im.resize((math.ceil(im.width * k), math.ceil(im.height * k)), Image.NEAREST)


def font(name: str, size: int) -> ImageFont.FreeTypeFont:
    files = {"marker": "permanent_marker.ttf", "pixel": "PressStart2P-Regular.ttf", "ink": "ink_yugo.otf"}
    return ImageFont.truetype(str(ASSETS / "fonts" / files[name]), size)


def glow(layer: Image.Image, radius: float, strength: float = 1.0) -> Image.Image:
    """A blurred copy of a layer, for additive-looking glow (alpha scaled by strength)."""
    g = layer.filter(ImageFilter.GaussianBlur(radius))
    if strength != 1.0:
        g.putalpha(g.getchannel("A").point(lambda v: min(255, int(v * strength))))
    return g


def add_light(img: Image.Image, light: Image.Image) -> None:
    """Additive blend of an RGBA light layer (its alpha used as intensity) onto img."""
    from PIL import ImageChops
    rgb = Image.composite(light.convert("RGB"), Image.new("RGB", light.size), light.getchannel("A"))
    base = img.convert("RGB")
    out = ImageChops.add(base, rgb)
    img.paste(out.convert("RGBA"))


# ---------- rendering ----------

def render(scene, compare: bool = True, only: tuple[float, float] | None = None) -> Path:
    OUT.mkdir(exist_ok=True)
    name = scene.__name__.split(".")[-1]
    dur = scene.END - scene.START
    path = OUT / f"{name}.mp4"
    cmd = ["ffmpeg", "-v", "error", "-y",
           "-f", "rawvideo", "-pix_fmt", "rgb24", "-s", f"{W}x{H}", "-r", str(FPS), "-i", "-",
           "-ss", f"{scene.START:.3f}", "-t", f"{dur:.3f}", "-i", str(REF),
           "-map", "0:v", "-map", "1:a", "-c:v", "libx264", "-preset", "medium", "-crf", "16",
           "-pix_fmt", "yuv420p", "-c:a", "aac", "-b:a", "192k", "-shortest", str(path)]
    proc = subprocess.Popen(cmd, stdin=subprocess.PIPE)
    n = round(dur * FPS)
    for i in range(n):
        t = i / FPS
        img = Image.new("RGBA", (W, H), (0, 0, 0, 255))
        scene.draw(t, img)
        proc.stdin.write(img.convert("RGB").tobytes())
    proc.stdin.close()
    proc.wait()
    if compare:
        cmp = OUT / f"{name}_compare.mp4"
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", str(path),
                        "-ss", f"{scene.START:.3f}", "-t", f"{dur:.3f}", "-i", str(REF),
                        "-filter_complex", "[0:v]scale=960:540[a];[1:v]scale=960:540[b];[a][b]hstack[v]",
                        "-map", "[v]", "-map", "0:a", "-c:v", "libx264", "-crf", "20", "-c:a", "copy",
                        str(cmp)], check=True)
    return path


def stills(scene, times: list[float], cols: int = 4) -> Path:
    """A contact sheet of the scene at the given times (for quick checks without a video player)."""
    OUT.mkdir(exist_ok=True)
    tw, th = 480, 270
    rows = math.ceil(len(times) / cols)
    sheet = Image.new("RGB", (cols * tw, rows * th), (20, 20, 20))
    d = ImageDraw.Draw(sheet)
    for i, t in enumerate(times):
        img = Image.new("RGBA", (W, H), (0, 0, 0, 255))
        scene.draw(t, img)
        sheet.paste(img.convert("RGB").resize((tw, th), Image.BILINEAR), ((i % cols) * tw, (i // cols) * th))
        d.text(((i % cols) * tw + 4, (i // cols) * th + 2), f"{t:.2f}", fill=(255, 255, 0))
    p = OUT / f"{scene.__name__.split('.')[-1]}_stills.png"
    sheet.save(p)
    return p


# ---------- game timing (ticks per drawing, fighter/fighter_visuals.gd ANIMATIONS) ----------

TICKS = {
    "idle": [8, 8, 8, 8], "run": [5] * 6, "crouch": [2, 2], "jump": [4, 4], "fall": [6, 6], "helpless": [6, 6],
    "shield": [1], "dizzy": [10, 10], "hurt": [4, 4], "spot_dodge": [3, 12, 5], "roll": [6, 6, 6, 6],
    "air_dodge": [4, 4], "jab": [2, 2, 3, 4, 3], "down_tilt": [3, 2, 3, 4, 3], "up_tilt": [3, 2, 4, 4, 4],
    "side_tilt": [4, 3, 3, 5, 5], "neutral_air": [2, 1, 6, 3, 3], "forward_air": [3, 2, 3, 4, 3],
    "back_air": [3, 3, 3, 4, 4], "up_air": [2, 2, 4, 4, 3], "down_air": [3, 3, 3, 4, 4],
    "neutral_special_charge": [6, 6], "neutral_special": [3, 4, 5, 5], "down_special": [5, 5, 6, 6, 6],
    "side_special": [5, 5, 6, 6], "up_special": [4, 12, 1],
}


def move_frame(char: str, name: str, t: float, slow: float = 1.0, ticks: list[int] | None = None) -> Image.Image:
    """A one-shot animation at the game's own timing (60 ticks/s, `slow` stretches it); holds the last drawing."""
    ticks = ticks or TICKS[name]
    frames = anim(char, name, len(ticks))
    tick = t * 60 / slow
    for i, d in enumerate(ticks):
        tick -= d
        if tick < 0:
            return frames[i]
    return frames[-1]


def move_length(name: str, slow: float = 1.0) -> float:
    return sum(TICKS[name]) / 60 * slow


# ---------- stage plates (rendered by godot/plates.gd: the game world drawn 4x) ----------

PLATES = OUT / "plates"
PLATE_SCALE = 4          # plate pixels per world pixel
SPRITE_PX = 0.75         # world pixels per sprite pixel (fighter_visuals.gd DRAWN_SIZE / 64)
MAIN_TOP, SIDE_TOP, TOP_TOP = 192, 150, 108       # walkable tops (world y)


@lru_cache(maxsize=None)
def plate(stage: str, layer: str) -> Image.Image:
    return Image.open(PLATES / f"{stage}_{layer}.png").convert("RGBA")


class StageCam:
    """A view of a stage: world point (cx, cy) at screen centre, `zoom` screen px per plate px.
    Draw `back`, then fighters with `fighter`, then `front`."""

    def __init__(self, stage: str, cx: float, cy: float, zoom: float):
        self.stage, self.zoom = stage, max(zoom, 1.0)
        hw, hh = W / self.zoom / 2, H / self.zoom / 2      # keep the view inside the plate
        self.cx = min(max(cx * PLATE_SCALE, hw), W - hw)
        self.cy = min(max(cy * PLATE_SCALE, hh), H - hh)

    def _layer(self, img: Image.Image, layer: str) -> None:
        z = self.zoom
        w, h = W / z, H / z
        box = (self.cx - w / 2, self.cy - h / 2, self.cx + w / 2, self.cy + h / 2)
        img.alpha_composite(plate(self.stage, layer).resize((W, H), Image.NEAREST, box=box))

    def back(self, img: Image.Image) -> None:
        self._layer(img, "back")

    def front(self, img: Image.Image) -> None:
        self._layer(img, "front")

    def to_screen(self, x: float, y: float) -> tuple[float, float]:
        return ((x * PLATE_SCALE - self.cx) * self.zoom + W / 2, (y * PLATE_SCALE - self.cy) * self.zoom + H / 2)

    @property
    def k(self) -> int:
        return max(1, round(SPRITE_PX * PLATE_SCALE * self.zoom))

    def fighter(self, img: Image.Image, spr: Image.Image, x: float, y: float, facing: int = 1, alpha: float = 1.0):
        sx, sy = self.to_screen(x, y)
        paste_sprite(img, spr, self.k, sx, sy, flip=facing < 0, alpha=alpha)


# ---------- the veterans' hero close-up ----------

def hero(img: Image.Image, lt: float, char: str, cam: StageCam | None, ring_at: float, reveal_by: float,
         zoom: tuple[float, float], dur: float, offset: tuple[float, float] = (0, 0), crop_y: float = 0.08,
         flash: float = 85) -> None:
    """A big portrait on black; a golden ring sweeps up it at `ring_at` and the stage (`cam`) fades in
    behind by `reveal_by`. `offset(lt)` style entries are done by the caller through `offset`."""
    reveal = phase(lt, ring_at + 0.3, reveal_by)
    if cam is not None and reveal > 0:
        layer = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        cam.back(layer)
        cam.front(layer)
        layer.putalpha(layer.getchannel("A").point(lambda v: int(v * reveal)))
        img.alpha_composite(layer)
    p = portrait(char)
    z = lerp(zoom[0], zoom[1], ease_in_out(phase(lt, 0, dur)))
    pw, ph = int(p.width * z), int(p.height * z)
    pim = p.resize((pw, ph), Image.NEAREST)
    img.alpha_composite(pim, (int(W / 2 - pw / 2 + offset[0]), int(H - ph + ph * crop_y + offset[1])))

    rp = phase(lt, ring_at, ring_at + 0.55)
    if 0 < rp < 1:
        light = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        d = ImageDraw.Draw(light)
        cy = lerp(H * 0.95, H * 0.35, ease_in_out(rp))
        rw = lerp(500, 1300, rp)
        rh = rw * 0.09
        a = int(255 * math.sin(rp * math.pi))
        d.ellipse([W / 2 - rw, cy - rh, W / 2 + rw, cy + rh], outline=(255, 210, 120, a), width=14)
        lit = glow(light, 22, 2.2)
        lit.alpha_composite(light)
        add_light(img, lit)
    f = max(0.0, 1 - abs(lt - (ring_at + 0.3)) / 0.25)
    if f > 0:
        add_light(img, Image.new("RGBA", (W, H), (255, 230, 180, int(flash * f))))


def white(img: Image.Image, amount: float, color=(255, 255, 255)) -> None:
    if amount > 0:
        img.alpha_composite(Image.new("RGBA", (W, H), (*color, int(255 * clamp(amount)))))


# ---------- game footage (recorded with Godot's Movie Maker into out/capture/) ----------

CAPTURES = OUT / "capture"


def footage(img: Image.Image, name: str, t0: float, lt: float, view0=(960, 540, 1.0), view1=None,
            dur: float = 1.0, blur: float = 0.0) -> None:
    """Paint capture `name` at time t0 + lt, cropped to a view (cx, cy, zoom) that eases from view0 to
    view1 over `dur` seconds. Zoom 1 is the whole frame; 2 shows a quarter of it, pixels doubled."""
    import numpy as np
    from ref_frames import frames
    fr = frames(round(t0, 3), round(t0 + dur + 0.1, 3), str(CAPTURES / f"{name}.avi"))
    i = min(int(round(lt * FPS)), len(fr) - 1)
    v1 = view1 or view0
    p = ease_in_out(phase(lt, 0, dur))
    cx, cy, z = (lerp(a, b, p) for a, b in zip(view0, v1))
    w, h = W / z, H / z
    cx = min(max(cx, w / 2), W - w / 2)
    cy = min(max(cy, h / 2), H - h / 2)
    src = Image.fromarray(fr[i])
    out = src.resize((W, H), Image.NEAREST if z > 1.01 else Image.BILINEAR,
                     box=(cx - w / 2, cy - h / 2, cx + w / 2, cy + h / 2))
    if blur:
        out = out.filter(ImageFilter.GaussianBlur(blur))
    img.paste(out.convert("RGBA"))
