"""Shared helpers for the trailer scenes.

Each scene is a module `scene_NN_<name>.py` with START, END (seconds in the reference audio) and a
`draw(t, img)` function that paints frame time `t` (seconds from the scene start) onto a 1920x1080
RGBA image. `render(module)` writes out/<scene>.mp4 with the matching slice of the reference audio,
and out/<scene>_compare.mp4 with the reference video beside it. A scene may list sound effects
to lay over the music: SFX = [(scene seconds, file under assets/sfx, gain dB), ...].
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

def sfx_mix(events: list[tuple[float, str, float]], music: str, first_input: int) -> tuple[list[str], str]:
    """Sound effects over the reference music: events are (seconds into the music, file under
    assets/sfx, gain in dB). Returns the extra ffmpeg inputs and a filter_complex ending in [aout]."""
    args, chains, labels = [], [], [music]
    for i, (at, f, gain) in enumerate(events):
        args += ["-i", str(ASSETS / "sfx" / f)]
        ms = max(0, round(at * 1000))
        chains.append(f"[{first_input + i}:a]aformat=sample_rates=48000:channel_layouts=stereo,"
                      f"volume={gain}dB,adelay={ms}|{ms}[s{i}]")
        labels.append(f"[s{i}]")
    chains.append(f"{''.join(labels)}amix=inputs={len(labels)}:normalize=0:duration=first,"
                  f"alimiter=limit=0.95[aout]")
    return args, ";".join(chains)


def render(scene, compare: bool = True, only: tuple[float, float] | None = None) -> Path:
    OUT.mkdir(exist_ok=True)
    name = scene.__name__.split(".")[-1]
    dur = scene.END - scene.START
    path = OUT / f"{name}.mp4"
    extra, mix = sfx_mix(getattr(scene, "SFX", []), "[1:a]", 2)
    cmd = ["ffmpeg", "-v", "error", "-y",
           "-f", "rawvideo", "-pix_fmt", "rgb24", "-s", f"{W}x{H}", "-r", str(FPS), "-i", "-",
           "-ss", f"{scene.START:.3f}", "-t", f"{dur:.3f}", "-i", str(REF), *extra,
           "-filter_complex", mix,
           "-map", "0:v", "-map", "[aout]", "-c:v", "libx264", "-preset", "medium", "-crf", "16",
           "-pix_fmt", "yuv420p", "-c:a", "aac", "-b:a", "192k", str(path)]
    proc = subprocess.Popen(cmd, stdin=subprocess.PIPE)
    n = round(scene.END * FPS) - round(scene.START * FPS)   # absolute frame grid: scenes join without drift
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


# ---------- Final Smash aura ----------

def aura(img: Image.Image, layer: Image.Image, t: float, strength: float = 1.0) -> None:
    """A flickering fire glow around everything drawn on `layer` (a W x H RGBA layer), added onto img,
    then the layer itself on top. Worked out at quarter size for speed."""
    from PIL import ImageChops
    if strength <= 0:
        img.alpha_composite(layer)
        return
    small = layer.getchannel("A").resize((W // 4, H // 4), Image.BILINEAR)
    grow = small.filter(ImageFilter.MaxFilter(7))
    outer = grow.filter(ImageFilter.GaussianBlur(13 + 2 * math.sin(t * 23)))
    inner = grow.filter(ImageFilter.GaussianBlur(3 + math.sin(t * 31 + 1)))
    # flicker: a moving vertical-ish noise mask makes flame tongues
    tongues = Image.effect_noise((W // 16, H // 16), 90).resize((W // 4, H // 4), Image.BICUBIC)
    tongues = ImageChops.offset(tongues, 0, int(-t * 120) % (H // 4))
    outer = ImageChops.multiply(outer, tongues.point(lambda v: min(255, 80 + v)))
    k = strength
    red = Image.merge("RGBA", (outer.point(lambda v: int(min(255, v * 4 * k))), outer.point(lambda v: int(min(255, v * 1.6 * k))),
                               outer.point(lambda v: int(v * 0.25 * k)), outer.point(lambda v: int(min(255, v * 4.5 * k)))))
    yel = Image.merge("RGBA", (inner.point(lambda v: int(min(255, v * 3 * k))), inner.point(lambda v: int(min(255, v * 2.3 * k))),
                               inner.point(lambda v: int(v * 0.9 * k)), inner.point(lambda v: int(min(255, v * 3 * k)))))
    red.alpha_composite(yel)
    add_light(img, red.resize((W, H), Image.BILINEAR))
    img.alpha_composite(layer)


def glow_dot(img: Image.Image, x: float, y: float, r: float, color=(255, 230, 120), amount: float = 1.0) -> None:
    """A soft additive spot of light (glowing eyes, sparks)."""
    if amount <= 0:
        return
    pad = int(r * 3)
    spot = Image.new("RGBA", (pad * 2, pad * 2), (0, 0, 0, 0))
    ImageDraw.Draw(spot).ellipse([pad - r, pad - r, pad + r, pad + r], fill=(*color, int(255 * clamp(amount))))
    spot = glow(spot, r * 0.8, 2.0)
    layer = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    layer.alpha_composite(spot, (int(x - pad), int(y - pad)))
    add_light(img, layer)


# ---------- newcomer name card ----------

def name_card(img: Image.Image, name: str, amount: float = 1.0, top: bool = True, band_h: int = 300) -> None:
    """The reference's name card: a black band (top or bottom) with a small underlined "Nykommer" and
    the name big in a condensed bold serif. `amount` 0..1 slides/fades it in."""
    if amount <= 0:
        return
    band = Image.new("RGBA", (W, band_h), (0, 0, 0, 235))
    d = ImageDraw.Draw(band)
    small = ImageFont.truetype("/usr/share/fonts/truetype/liberation/LiberationSerif-Regular.ttf", 52)
    big = ImageFont.truetype("/usr/share/fonts/truetype/noto/NotoSerifDisplay-Bold.ttf", 230)
    # the name, squeezed to 72 % width (the reference's condensed look), placed by its baseline so a
    # letter hanging below the line (the J of SJIPPEPIGEN) can't push it up and off the band
    text = name.upper()
    ascent, descent = big.getmetrics()
    tw = int(d.textlength(text, font=big)) + 20
    tl = Image.new("RGBA", (tw, ascent + descent + 20), (0, 0, 0, 0))
    ImageDraw.Draw(tl).text((10, 10 + ascent), text, font=big, fill=(255, 255, 255, 255), anchor="ls")
    tl = tl.resize((int(tl.width * 0.72), tl.height), Image.LANCZOS)
    x, baseline = 120, band_h - 52
    band.alpha_composite(tl, (x, baseline - 10 - ascent))
    cap_top = baseline + big.getbbox("H", anchor="ls")[1]
    sb = d.textbbox((0, 0), "Nykommer", font=small)
    sx, sy = x + 70, cap_top - (sb[3] - sb[1]) - 26
    d.text((sx - sb[0], sy - sb[1]), "Nykommer", font=small, fill=(255, 255, 255, 255))
    d.line([(sx - 20, sy + (sb[3] - sb[1]) + 10), (sx + (sb[2] - sb[0]) + 20, sy + (sb[3] - sb[1]) + 10)],
           fill=(255, 255, 255, 255), width=3)
    a = clamp(amount)
    if a < 1:
        band.putalpha(band.getchannel("A").point(lambda v: int(v * a)))
    img.alpha_composite(band, (0, 0 if top else H - band_h))


# ---------- Pia's cargo bike (pixel art, drawn here) ----------

BIKE_W, BIKE_H = 76, 46
BIKE_REAR, BIKE_FRONT, BIKE_R = (15, 33), (61, 35), 11     # wheel hubs and radius (bike pixels)
BIKE_SEAT = (24, 13)                                          # where the rider sits


def bike(spin: float) -> Image.Image:
    """A Danish cargo bike (a wooden box in front), side view facing right, wheels turned by `spin` radians.
    One bike pixel = one sprite pixel: scale it like a fighter."""
    im = Image.new("RGBA", (BIKE_W, BIKE_H), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    frame, dark, tyre, wood, wood_d, metal = ((38, 92, 70, 255), (24, 30, 28, 255), (30, 30, 34, 255),
                                              (176, 120, 62, 255), (120, 78, 40, 255), (196, 200, 206, 255))
    for (hx, hy), r in ((BIKE_REAR, BIKE_R), (BIKE_FRONT, BIKE_R - 2)):
        d.ellipse([hx - r, hy - r, hx + r, hy + r], outline=tyre, width=2)
        for i in range(6):
            a = spin + i * math.pi / 3
            d.line([(hx, hy), (hx + (r - 2) * math.cos(a), hy + (r - 2) * math.sin(a))], fill=metal, width=1)
        d.rectangle([hx - 1, hy - 1, hx + 1, hy + 1], fill=dark)
    # frame: rear hub -> crank -> seat post, top tube to the head tube, long tube to the front hub
    crank = (28, 32)
    d.line([BIKE_REAR, crank], fill=frame, width=2)
    d.line([BIKE_REAR, (24, 16)], fill=frame, width=2)
    d.line([crank, (24, 16)], fill=frame, width=2)
    d.line([(24, 18), (40, 16)], fill=frame, width=2)
    d.line([crank, (44, 34)], fill=frame, width=2)
    d.line([(44, 34), BIKE_FRONT], fill=frame, width=2)
    d.line([(40, 16), (42, 6)], fill=frame, width=2)            # steerer up to the handlebar
    d.line([(38, 6), (45, 6)], fill=dark, width=2)               # handlebar
    d.rectangle([20, 12, 28, 14], fill=dark)                     # saddle
    # the crank and pedals, turning
    for s in (0, math.pi):
        a = spin * 0.6 + s
        px, py = crank[0] + 4 * math.cos(a), crank[1] + 4 * math.sin(a)
        d.line([crank, (px, py)], fill=metal, width=1)
        d.rectangle([px - 1.5, py - 0.5, px + 1.5, py + 0.5], fill=dark)
    # the wooden box over the front wheel
    d.polygon([(46, 14), (74, 14), (72, 30), (48, 30)], fill=wood, outline=wood_d)
    d.line([(47, 22), (73, 22)], fill=wood_d, width=1)
    return im
