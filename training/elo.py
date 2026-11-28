"""Ratings from game results (Bradley-Terry, shown on the Elo scale)."""
import math

import numpy as np


def fit(n: int, games: list[tuple[int, int, float]], iters: int = 500, prior: float = 1.0) -> np.ndarray:
    """Elo-scale ratings for players 0..n-1 from (a, b, score of a: 1, 0.5 or 0) games.

    Every player also gets `prior` virtual draws against an average player, so a player that
    won or lost everything still gets a finite rating. Ratings are centred on 1000.
    """
    wins = np.full(n, prior * 0.5)       # wins incl. half of the virtual draws
    pair = np.zeros((n, n))
    for a, b, s in games:
        wins[a] += s
        wins[b] += 1.0 - s
        pair[a, b] += 1
        pair[b, a] += 1
    strength = np.ones(n)
    for _ in range(iters):
        denom = prior / (strength + 1.0)
        denom = denom + (pair / (strength[:, None] + strength[None, :])).sum(axis=1)
        new = wins / np.maximum(denom, 1e-12)
        new /= math.exp(np.mean(np.log(np.maximum(new, 1e-12))))
        if np.allclose(new, strength, rtol=1e-7):
            strength = new
            break
        strength = new
    return 1000.0 + 400.0 * np.log10(np.maximum(strength, 1e-12))


def pick_levels(ratings: np.ndarray, levels: int = 5, low_fraction: float = 0.0,
                allowed: list[int] | None = None) -> list[int]:
    """Indices for levels 1..levels, among `allowed` (default: all): the strongest is the top
    level, the lowest sits `low_fraction` of the way up from the weakest allowed, the others
    evenly in between by rating."""
    allowed_set = set(range(len(ratings)) if allowed is None else allowed)
    lo = min(float(ratings[i]) for i in allowed_set)
    hi = max(float(ratings[i]) for i in allowed_set)
    start = lo + low_fraction * (hi - lo)
    targets = np.linspace(start, hi, levels)
    chosen: list[int] = []
    for t in targets:
        order = np.argsort(np.abs(ratings - t))
        order = [int(i) for i in order if int(i) in allowed_set]
        pick = next((i for i in order if i not in chosen), order[0])
        chosen.append(pick)
    chosen[-1] = max(allowed_set, key=lambda i: ratings[i])
    return chosen
