import os
import sys
import time

import numpy as np
import pytest

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))

import config  # noqa: E402
import rewards  # noqa: E402
from godot_env import GodotVecEnv, decode_floats, encode_ints  # noqa: E402


def test_wire_round_trip():
    payload = encode_ints([3, -1, 44])
    assert payload[:4] == (3).to_bytes(4, "little")
    assert np.frombuffer(payload[4:], "<i4").tolist() == [3, -1, 44]
    floats = np.array([1.5, -2.0], "<f4").tobytes()
    assert decode_floats(floats).tolist() == [1.5, -2.0]


def _info(own_p, own_s, opp_p, opp_s, done=0, result=0, timeout=0):
    return np.array([[own_p, own_s, opp_p, opp_s, done, result, timeout, 0]], np.float32)


def test_damage_rewards():
    r, _ = rewards.compute(_info(0, 3, 0, 3), _info(5, 3, 12, 3))
    expected = 12 * config.REWARD["damage_dealt"] + 5 * config.REWARD["damage_taken"] + config.REWARD["alive_penalty"]
    assert r[0] == pytest.approx(expected)


def test_ko_ignores_percent_reset():
    r, s = rewards.compute(_info(0, 3, 80, 3), _info(0, 3, 0, 2))
    assert s["kos"][0] == 1
    assert r[0] == pytest.approx(1.0 + config.REWARD["alive_penalty"])


def test_win_and_loss():
    r, _ = rewards.compute(_info(0, 3, 50, 1), _info(0, 3, 0, 0, done=1, result=1))
    assert r[0] == pytest.approx(1.0 + 2.0)
    r, _ = rewards.compute(_info(50, 1, 0, 3), _info(0, 0, 0, 3, done=1, result=-1))
    rest = config.MAX_TICKS / config.TICKS_PER_ACTION * config.REWARD["alive_penalty"]
    assert r[0] == pytest.approx(-1.0 - 2.0 + config.REWARD["alive_penalty"] + rest, rel=1e-4)


def test_losing_early_is_never_better_than_a_timeout():
    early = _info(0, 0, 0, 3, done=1, result=-1)
    early[0, 7] = 600
    r_loss, _ = rewards.compute(_info(50, 1, 0, 3), early)
    decisions_left = (config.MAX_TICKS - 600) / config.TICKS_PER_ACTION
    assert r_loss[0] < config.REWARD["timeout"] + config.REWARD["alive_penalty"] * decisions_left


def test_timeout_is_punished():
    r, _ = rewards.compute(_info(0, 3, 0, 3), _info(0, 3, 0, 3, done=1, timeout=1))
    assert r[0] == pytest.approx(config.REWARD["timeout"] + config.REWARD["alive_penalty"])


def test_next_prev_resets_finished():
    info = _info(40, 0, 10, 2, done=1, result=-1)
    prev = rewards.next_prev(info)
    assert prev[0, 0] == 0 and prev[0, 1] == 3 and prev[0, 3] == 3


@pytest.mark.slow
def test_smoke_runner_random_actions():
    env = GodotVecEnv(workers=1, matches=2, port=9199, seed=1)
    try:
        obs, info = env.start()
        assert obs.shape == (4, config.OBS_SIZE)
        assert info.shape == (4, config.INFO_SIZE)
        rng = np.random.default_rng(0)
        chars = np.full(4, config.CASPER)
        dones = 0
        steps = 2000
        start = time.time()
        for _ in range(steps):
            obs, info = env.step(rng.integers(0, config.ACTIONS, 4), chars)
            dones += int(info[:, 4].sum())
            assert np.isfinite(obs).all()
        rate = steps / (time.time() - start)
        print(f"\n{rate:.0f} decisions/s per runner (2 matches), dones={dones}")
        assert info[:, 7].max() > 0
    finally:
        env.close()


@pytest.mark.slow
def test_headless_cpu_vs_cpu_match_ends():
    import subprocess
    if not (config.MODELS_DIR / "level_5.json").exists():
        pytest.skip("no exported model")
    out = subprocess.run(
        [config.GODOT, "--headless", "--path", str(config.GAME_DIR), "--", "--stage=fc",
         "--char=casper", "--p2char=casper", "--p1=cpu", "--seed=3", "--autoquit", "--speed=10",
         "--max-ticks=3000"], capture_output=True, text=True, timeout=300)
    line = next(l for l in out.stdout.splitlines() if l.startswith("RESULT:"))
    kind = line.split()[1]
    assert kind in ("P1_WIN", "P2_WIN", "DRAW", "TIMEOUT")
    assert out.returncode == (1 if kind == "TIMEOUT" else 0)


def test_migrate_widen_keeps_behaviour():
    import torch
    from migrate import widen
    from model import ActorCritic
    old = ActorCritic(obs_size=config.OBS_V1_SIZE)
    new = ActorCritic()
    new.load_state_dict(widen(old.state_dict()))
    x = torch.randn(3, config.OBS_V1_SIZE)
    x_new = torch.cat([x, torch.randn(3, config.OBS_SIZE - config.OBS_V1_SIZE)], dim=1)
    assert torch.allclose(old.logits(x), new.logits(x_new), atol=1e-6)
    assert torch.allclose(old.value(x), new.value(x_new), atol=1e-6)
