"""Rewards from the runners' info rows (docs/specs/trained-cpu.md#training-python-side).

Info row: own %, own stocks, opponent %, opponent stocks, done, result (1 win, -1 loss, 0),
timeout, tick.
"""
import numpy as np

import config

START_STOCKS = 3.0


def start_info(n: int) -> np.ndarray:
    info = np.zeros((n, config.INFO_SIZE), dtype=np.float32)
    info[:, 1] = START_STOCKS
    info[:, 3] = START_STOCKS
    return info


def compute(prev: np.ndarray, info: np.ndarray, r: dict = config.REWARD) -> tuple[np.ndarray, dict]:
    """Rewards for one decision step and counts of what happened (per agent arrays)."""
    own_stock_lost = np.maximum(prev[:, 1] - info[:, 1], 0.0)
    opp_stock_lost = np.maximum(prev[:, 3] - info[:, 3], 0.0)
    # Percent goes back to 0 on a KO; only count growth while the stock is kept.
    taken = np.where(own_stock_lost > 0, 0.0, np.maximum(info[:, 0] - prev[:, 0], 0.0))
    dealt = np.where(opp_stock_lost > 0, 0.0, np.maximum(info[:, 2] - prev[:, 2], 0.0))
    done = info[:, 4] > 0.5
    result = info[:, 5]
    timeout = info[:, 6] > 0.5
    reward = (dealt * r["damage_dealt"] + taken * r["damage_taken"]
              + opp_stock_lost * r["ko"] + own_stock_lost * r["stock_lost"]
              + (result > 0.5) * r["win"] + (result < -0.5) * r["loss"]
              + timeout * r["timeout"])
    opponent_alive = info[:, 3] > 0
    reward = reward + opponent_alive * r["alive_penalty"]
    # A loser still pays the time penalty for the rest of the match, so losing quickly is never
    # a way out of it; only winning quickly is.
    left = np.maximum(config.MAX_TICKS - info[:, 7], 0.0) / config.TICKS_PER_ACTION
    reward = reward + (result < -0.5) * left * r["alive_penalty"]
    stats = {"dealt": dealt, "taken": taken, "kos": opp_stock_lost, "lost": own_stock_lost,
             "done": done, "result": result, "timeout": timeout}
    return reward.astype(np.float32), stats


def next_prev(info: np.ndarray) -> np.ndarray:
    """The 'previous' info for the next step: a finished match starts over at 0 % and 3 stocks."""
    prev = info.copy()
    done = info[:, 4] > 0.5
    prev[done] = start_info(int(done.sum()))
    return prev
