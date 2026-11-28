"""Starts a run from another run's model when the observation grew (features are only ever
appended, docs/specs/trained-cpu.md#observation): the first layer gets zero weights for the new
inputs, so the model plays exactly as before until training teaches it to use them.

    uv run migrate.py --source casper1 --target all1 [--pool 10]
"""
import argparse

import torch

import config
from model import ActorCritic

FIRST_LAYERS = ("actor.0.weight", "critic.0.weight")


def widen(state: dict, new_size: int = config.OBS_SIZE) -> dict:
    out = dict(state)
    for key in FIRST_LAYERS:
        if key not in out:
            continue
        w = out[key]
        if w.shape[1] == new_size:
            continue
        if w.shape[1] > new_size:
            raise ValueError(f"{key} has {w.shape[1]} inputs, more than {new_size}")
        grown = torch.zeros((w.shape[0], new_size), dtype=w.dtype)
        grown[:, :w.shape[1]] = w
        out[key] = grown
    return out


def widen_actor(actor_state: dict, new_size: int = config.OBS_SIZE) -> dict:
    """The same for an actor-only state dict (pool snapshots: keys '0.weight', ...)."""
    return {k[len("actor."):]: v for k, v in
            widen({"actor." + k: v for k, v in actor_state.items()}, new_size).items()}


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--source", required=True)
    parser.add_argument("--target", required=True)
    parser.add_argument("--pool", type=int, default=10, help="newest pool snapshots to bring along")
    args = parser.parse_args()
    src = config.RUNS_DIR / args.source
    dst = config.RUNS_DIR / args.target
    if (dst / "latest.pt").exists():
        raise SystemExit(f"{dst} already has a run")
    (dst / "pool").mkdir(parents=True, exist_ok=True)
    state = torch.load(src / "latest.pt", map_location="cpu", weights_only=False)
    model = ActorCritic()
    model.load_state_dict(widen(state["model"]))
    snaps = sorted(int(p.stem) for p in (src / "pool").glob("*.pt"))[-args.pool:]
    for u in snaps:
        snap = torch.load(src / "pool" / f"{u:06d}.pt", map_location="cpu")
        snap["actor"] = widen_actor(snap["actor"])
        torch.save(snap, dst / "pool" / f"{u:06d}.pt")
    torch.save({"model": model.state_dict(), "update": state["update"],
                "total_steps": state["total_steps"], "migrated_from": args.source,
                "pool": {"updates": snaps, "results": {}}}, dst / "latest.pt")
    print(f"{args.target}: from {args.source} update {state['update']}, pool {snaps}")


if __name__ == "__main__":
    main()
