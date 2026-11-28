import os
import sys

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))

import elo  # noqa: E402


def test_stronger_player_rates_higher():
    games = [(0, 1, 0.0)] * 8 + [(0, 1, 1.0)] * 2 + [(1, 2, 0.0)] * 8 + [(1, 2, 1.0)] * 2
    r = elo.fit(3, games)
    assert r[2] > r[1] > r[0]


def test_unbeaten_player_is_finite():
    r = elo.fit(2, [(0, 1, 1.0)] * 20)
    assert r[0] > r[1] and abs(r[0]) < 5000


def test_pick_levels_ends_at_best():
    import numpy as np
    r = np.array([800, 850, 900, 1000, 1100, 1200, 1300, 1250])
    levels = elo.pick_levels(r)
    assert len(levels) == 5 and len(set(levels)) == 5
    assert levels[-1] == 6
    assert r[levels[0]] < r[levels[2]] < r[levels[4]]


def test_pick_levels_skips_disallowed():
    import numpy as np
    r = np.array([400, 800, 830, 950, 1180, 1370])
    levels = elo.pick_levels(r, allowed=[1, 2, 3, 4, 5])
    assert 0 not in levels and levels[-1] == 5
