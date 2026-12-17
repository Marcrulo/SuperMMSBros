"""Frames lifted from the reference trailer (for the logo shots), and tracking of the logo's motion."""
from __future__ import annotations

import subprocess
from functools import lru_cache

import cv2
import numpy as np

from common import FPS, H, REF, W


@lru_cache(maxsize=12)
def frames(start: float, end: float, src: str = str(REF)) -> np.ndarray:
    """Frames [start, end) of a video (default: the reference) at 30 fps, as an (n, H, W, 3) RGB array."""
    n = round((end - start) * FPS)
    raw = subprocess.run(["ffmpeg", "-v", "error", "-ss", f"{start:.3f}", "-i", src, "-vf", f"fps={FPS},scale={W}:{H}:flags=neighbor", "-frames:v", str(n),
                          "-f", "rawvideo", "-pix_fmt", "rgb24", "-"], capture_output=True, check=True).stdout
    arr = np.frombuffer(raw, np.uint8)
    return arr.reshape(-1, H, W, 3)


def remove_watermark(frame: np.ndarray, box=(1580, 860, 1880, 1040)) -> np.ndarray:
    """Paints over the IGN mark in the bottom-right corner from its surroundings."""
    mask = np.zeros(frame.shape[:2], np.uint8)
    x0, y0, x1, y1 = box
    mask[y0:y1, x0:x1] = 255
    return cv2.inpaint(frame, mask, 9, cv2.INPAINT_TELEA)


def track(fr: np.ndarray, key: int, first: int, roi=(100, 300, 1800, 900)) -> list[np.ndarray | None]:
    """For each frame from `first`, the 2x3 similarity matrix taking frame `key` to it (None before `first`).
    Features come from the logo's area (`roi`), matched with ORB and fitted with RANSAC; the
    scale/angle/offset are then smoothed over time."""
    orb = cv2.ORB_create(4000)
    mask = np.zeros(fr.shape[1:3], np.uint8)
    x0, y0, x1, y1 = roi
    mask[y0:y1, x0:x1] = 255
    gray = lambda i: cv2.cvtColor(fr[i], cv2.COLOR_RGB2GRAY)
    kp_k, des_k = orb.detectAndCompute(gray(key), mask)
    bf = cv2.BFMatcher(cv2.NORM_HAMMING, crossCheck=True)
    params = []
    for i in range(len(fr)):
        if i < first:
            params.append(None)
            continue
        kp, des = orb.detectAndCompute(gray(i), mask)
        m = bf.match(des_k, des)
        src = np.float32([kp_k[x.queryIdx].pt for x in m])
        dst = np.float32([kp[x.trainIdx].pt for x in m])
        M, _ = cv2.estimateAffinePartial2D(src, dst, method=cv2.RANSAC, ransacReprojThreshold=3)
        s = float(np.hypot(M[0, 0], M[1, 0]))
        a = float(np.arctan2(M[1, 0], M[0, 0]))
        params.append([s, a, float(M[0, 2]), float(M[1, 2])])
    # smooth (a short moving average over the tracked frames)
    idx = [i for i, p in enumerate(params) if p is not None]
    arr = np.array([params[i] for i in idx])
    k = 5
    pad = np.pad(arr, ((k // 2, k // 2), (0, 0)), mode="edge")
    sm = np.array([pad[j:j + k].mean(0) for j in range(len(arr))])
    out: list[np.ndarray | None] = [None] * len(fr)
    for j, i in enumerate(idx):
        s, a, tx, ty = sm[j]
        out[i] = np.array([[s * np.cos(a), -s * np.sin(a), tx], [s * np.sin(a), s * np.cos(a), ty]])
    return out
