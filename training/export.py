"""Rates the pool's snapshots against each other and writes the five levels into the game.

    uv run export.py --run casper1 [--snapshots 12] [--games 240]

Best run while training is stopped (it uses the same runners and cores).
"""
import argparse
import json

import numpy as np
import torch

import config
import elo
import rewards
from godot_env import GodotVecEnv
from model import ActorCritic, write_actor
from pool import OpponentPool

DEVICE = torch.device("cuda" if torch.cuda.is_available() else "cpu")


def tournament(pool: OpponentPool, ids: list[int], games: int, workers: int, matches: int,
               port: int, characters: list[int], seed: int = 0) -> list[tuple[int, int, float]]:
    rng = np.random.default_rng(seed)
    env = GodotVecEnv(workers=workers, matches=matches, port=port, seed=seed)
    n_matches = env.n // 2
    results: list[tuple[int, int, float]] = []
    pairs: list[tuple[int, int] | None] = [None] * n_matches

    def new_pair() -> tuple[int, int]:
        a, b = rng.choice(len(ids), size=2, replace=False)
        return int(a), int(b)

    obs, info = env.start()
    for m in range(n_matches):
        pairs[m] = new_pair()
    try:
        while len(results) < games:
            obs_t = torch.as_tensor(obs, device=DEVICE)
            actions = torch.zeros(env.n, dtype=torch.long, device=DEVICE)
            with torch.no_grad():
                groups: dict[int, list[int]] = {}
                for m, (a, b) in enumerate(pairs):
                    groups.setdefault(ids[a], []).append(2 * m)
                    groups.setdefault(ids[b], []).append(2 * m + 1)
                for snap, idx in groups.items():
                    idx_t = torch.as_tensor(idx, device=DEVICE)
                    logits = pool.actor(snap)(obs_t[idx_t])
                    actions[idx_t] = torch.distributions.Categorical(logits=logits).sample()
            chars = rng.choice(characters, size=env.n)
            obs, info = env.step(actions.cpu().numpy(), chars)
            for m in range(n_matches):
                if info[2 * m, 4] < 0.5:
                    continue
                result = info[2 * m, 5]
                score = 1.0 if result > 0.5 else (0.0 if result < -0.5 else 0.5)
                a, b = pairs[m]
                results.append((a, b, score))
                pairs[m] = new_pair()
                if len(results) % 20 == 0:
                    print(f"  {len(results)}/{games} games", flush=True)
    finally:
        env.close()
    return results


def write_same(run_dir, run: str) -> None:
    """Every level is the run's latest model."""
    state = torch.load(run_dir / "latest.pt", map_location="cpu", weights_only=False)
    model = ActorCritic()
    model.load_state_dict(state["model"])
    config.MODELS_DIR.mkdir(parents=True, exist_ok=True)
    for level in range(1, 6):
        write_actor(model, str(config.MODELS_DIR / f"level_{level}.json"),
                    {"level": level, "run": run, "update": state["update"], "rating": None})
    print(f"levels 1-5: {run} update {state['update']}")


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--run", default="casper1")
    parser.add_argument("--snapshots", type=int, default=12)
    parser.add_argument("--games", type=int, default=240)
    parser.add_argument("--workers", type=int, default=config.WORKERS)
    parser.add_argument("--matches", type=int, default=config.MATCHES_PER_WORKER)
    parser.add_argument("--port", type=int, default=config.BASE_PORT + 50)
    parser.add_argument("--phase", type=int, default=0)
    parser.add_argument("--latest", action="store_true", help="also rate the run's latest model")
    parser.add_argument("--same", action="store_true",
                        help="no rating: the run's latest model becomes every level")
    args = parser.parse_args()

    run_dir = config.RUNS_DIR / args.run
    if args.same:
        write_same(run_dir, args.run)
        return
    pool = OpponentPool(run_dir / "pool", DEVICE)
    pool.updates = sorted(int(p.stem) for p in (run_dir / "pool").glob("*.pt"))
    if args.latest and (run_dir / "latest.pt").exists():
        state = torch.load(run_dir / "latest.pt", map_location=DEVICE, weights_only=False)
        model = ActorCritic().to(DEVICE)
        model.load_state_dict(state["model"])
        pool.add(model, state["update"])
        pool.updates = sorted(set(pool.updates))
    ups = pool.updates
    if len(ups) < 2:
        raise SystemExit("need at least two pool snapshots")
    pick = np.unique(np.linspace(0, len(ups) - 1, min(args.snapshots, len(ups))).round().astype(int))
    ids = [ups[i] for i in pick]
    print(f"rating {len(ids)} snapshots: {ids}", flush=True)
    chars = config.CURRICULUM[min(args.phase, len(config.CURRICULUM) - 1)]["characters"]
    games = tournament(pool, ids, args.games, args.workers, args.matches, args.port, chars)
    ratings = elo.fit(len(ids), games)
    for i, u in enumerate(ids):
        print(f"  update {u:6d}: {ratings[i]:7.1f}")
    # The untrained network (update 0) only shows how weak "random" is; it's never a level.
    allowed = [i for i, u in enumerate(ids) if u != 0] or list(range(len(ids)))
    levels = elo.pick_levels(ratings, allowed=allowed)
    config.MODELS_DIR.mkdir(parents=True, exist_ok=True)
    summary = []
    for level, i in enumerate(levels, start=1):
        model = ActorCritic().to(DEVICE)
        model.actor.load_state_dict(pool.actor(ids[i]).state_dict())
        meta = {"level": level, "run": args.run, "update": ids[i], "rating": round(float(ratings[i]), 1)}
        write_actor(model, str(config.MODELS_DIR / f"level_{level}.json"), meta)
        summary.append(meta)
        print(f"level {level}: update {ids[i]} (rating {ratings[i]:.0f})")
    with open(run_dir / "levels.json", "w") as f:
        json.dump({"levels": summary, "ratings": dict(zip(map(int, ids), map(float, ratings))),
                   "games": len(games)}, f, indent=1)


if __name__ == "__main__":
    main()
