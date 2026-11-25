#!/usr/bin/env python3
"""Cut the people out of the character portraits (docs/specs/menus.md#character-select).

The portraits (super-mms-bros/assets/fighters/portraits/slot_NN.png, 221x279) have a dark navy
background that is dithered into black toward the bottom: the same color as dark hair, dark
clothes and the pixel-art outlines. So no single color rule can find the background. Each
portrait is cut out in four steps:

1. Flood fill: whatever is near the corner color and reachable from the top, left and right edges
   is background. Good on light hair, but it leaks into dark clothes and hair.
2. GrabCut (OpenCV): learns color models of "person" and "background" from sure hints (the face
   is person; flood-filled pixels well away from the person, in the top half, are background) and
   cuts between them. Good on dark clothes, but it sometimes drops light hair.
3. Person = what either of them calls person, plus the hand hints below, plus the dark outline
   (dark, neutral pixels touching the person: the navy background is blue, outlines aren't).
4. Clean-up: only the biggest piece is kept and holes inside it are filled.

Writes super-mms-bros/assets/fighters/portraits/cutouts/slot_NN.png (RGBA, background
see-through). Run from the repo root after changing a portrait:  python3 tools/portrait_cutouts.py
Then import in Godot (godot --headless --path super-mms-bros --import).
Needs numpy and opencv-python.
"""
import glob
import os
import re

import cv2
import numpy as np

PORTRAITS = "super-mms-bros/assets/fighters/portraits"
OUT = os.path.join(PORTRAITS, "cutouts")

# Background: within this RGB distance of the corner's average color (as in the game's flood fill).
NEAR = 40
CORNER = 8
# The face, always person: an ellipse (center x, center y, radius x, radius y), portrait px.
FACE = (110.5, 140, 48, 62)
# Hand hints per portrait: extra ellipses that are always person, where both methods fail
# (Mads's dark hair dome against the dark background).
PERSON_HINTS = {
    "slot_11": [(110, 90, 63, 81)],  # Mads: dark hair dome
}
# The outline: dark (every channel below this) and neutral (blue no more than this over red).
OUTLINE_DARK = 48
OUTLINE_BLUE = 10
OUTLINE_REACH = 2
GRABCUT_ROUNDS = 8


def flood_background(img: np.ndarray) -> np.ndarray:
    """1 where the flood fill from the top, left and right edges reaches (background)."""
    bg = img[:CORNER, :CORNER].reshape(-1, 3).astype(float).mean(0)
    near = (np.linalg.norm(img.astype(float) - bg, axis=2) < NEAR).astype(np.uint8)
    _, labels = cv2.connectedComponents(near, connectivity=4)
    edge = np.concatenate([labels[0, :], labels[:, 0], labels[:, -1]])
    edge_near = np.concatenate([near[0, :], near[:, 0], near[:, -1]])
    seeds = set(edge[edge_near == 1].tolist())
    return np.isin(labels, list(seeds)).astype(np.uint8) & near


def ellipse(shape, cx, cy, rx, ry) -> np.ndarray:
    yy, xx = np.mgrid[: shape[0], : shape[1]]
    return ((xx - cx) / rx) ** 2 + ((yy - cy) / ry) ** 2 < 1


def cut(img: np.ndarray, hints) -> np.ndarray:
    """1 where the portrait is the person."""
    h, w, _ = img.shape
    flood = flood_background(img)
    flood_person = cv2.morphologyEx(1 - flood, cv2.MORPH_OPEN, np.ones((3, 3), np.uint8))

    sure = np.zeros((h, w), bool)
    for e in [FACE] + hints:
        sure |= ellipse((h, w), *e)

    mask = np.full((h, w), cv2.GC_PR_FGD, np.uint8)
    mask[flood == 1] = cv2.GC_PR_BGD
    far = cv2.erode(flood, np.ones((7, 7), np.uint8)) == 1
    far[int(h * 0.55):] = False
    mask[far] = cv2.GC_BGD
    mask[:2, :] = cv2.GC_BGD
    mask[sure] = cv2.GC_FGD
    bgd = np.zeros((1, 65), np.float64)
    fgd = np.zeros((1, 65), np.float64)
    cv2.grabCut(img, mask, None, bgd, fgd, GRABCUT_ROUNDS, cv2.GC_INIT_WITH_MASK)
    grab_person = ((mask == cv2.GC_FGD) | (mask == cv2.GC_PR_FGD)).astype(np.uint8)

    person = grab_person | flood_person | sure.astype(np.uint8)

    # The dark outline around the person (img is BGR).
    b, g, r = img[..., 0].astype(int), img[..., 1].astype(int), img[..., 2].astype(int)
    outline = (np.maximum(np.maximum(r, g), b) < OUTLINE_DARK) & (b - r <= OUTLINE_BLUE)
    for _ in range(OUTLINE_REACH):
        grown = cv2.dilate(person, np.ones((3, 3), np.uint8))
        person = person | (grown.astype(bool) & outline).astype(np.uint8)

    # The biggest piece, its holes filled.
    count, labels, stats, _ = cv2.connectedComponentsWithStats(person, connectivity=4)
    if count > 1:
        person = (labels == 1 + np.argmax(stats[1:, cv2.CC_STAT_AREA])).astype(np.uint8)
    _, labels = cv2.connectedComponents(1 - person, connectivity=4)
    outside = set(np.concatenate([labels[0, :], labels[:, 0], labels[:, -1], labels[-1, :]]).tolist())
    holes = ~np.isin(labels, list(outside)) & (person == 0)
    person[holes] = 1
    return person


def main() -> None:
    os.makedirs(OUT, exist_ok=True)
    for path in sorted(glob.glob(os.path.join(PORTRAITS, "slot_*.png"))):
        name = os.path.splitext(os.path.basename(path))[0]
        if not re.fullmatch(r"slot_\d\d", name):
            continue  # unused alternates
        img = cv2.imread(path, cv2.IMREAD_COLOR)
        person = cut(img, PERSON_HINTS.get(name, []))
        rgba = cv2.cvtColor(img, cv2.COLOR_BGR2BGRA)
        rgba[..., 3] = person * 255
        cv2.imwrite(os.path.join(OUT, name + ".png"), rgba)
        print(f"{name}: {person.mean() * 100:.0f}% person")


if __name__ == "__main__":
    main()
