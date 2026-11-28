"""The opponent pool: frozen snapshots of the learner's actor (docs/specs/trained-cpu.md)."""
import copy
from pathlib import Path

import numpy as np
import torch

import config
from model import ActorCritic

# Results remembered per snapshot (for picking opponents the learner still loses to).
WINDOW = 200
MAX_LOADED = 64


class OpponentPool:
    def __init__(self, folder: Path, device: torch.device):
        self.folder = folder
        self.device = device
        self.updates: list[int] = []               # snapshot ids = the update they were taken at
        self.results: dict[int, list[float]] = {}  # learner's results against each (1, 0, -1)
        self._actors: dict[int, torch.nn.Module] = {}

    def __len__(self) -> int:
        return len(self.updates)

    def path(self, update: int) -> Path:
        return self.folder / f"{update:06d}.pt"

    def add(self, model: ActorCritic, update: int) -> None:
        torch.save({"actor": model.actor.state_dict(), "update": update}, self.path(update))
        if update not in self.updates:
            self.updates.append(update)
            self.results[update] = []

    def actor(self, update: int) -> torch.nn.Module:
        if update not in self._actors:
            if len(self._actors) >= MAX_LOADED:
                self._actors.pop(next(iter(self._actors)))
            net = copy.deepcopy(ActorCritic().actor).to(self.device)
            net.load_state_dict(torch.load(self.path(update), map_location=self.device)["actor"])
            net.eval()
            self._actors[update] = net
        return self._actors[update]

    def record(self, update: int, result: float) -> None:
        r = self.results.setdefault(update, [])
        r.append(float(result))
        del r[:-WINDOW]

    def win_rate(self, update: int) -> float:
        r = self.results.get(update, [])
        return float(np.mean([x > 0 for x in r])) if r else 0.5

    def sample(self, rng: np.random.Generator) -> int:
        n = len(self.updates)
        recency = config.POOL_RECENT_WEIGHT ** (np.arange(n) / max(n - 1, 1))
        hardness = np.array([0.25 + (1.0 - self.win_rate(u)) for u in self.updates])
        w = recency * hardness
        return int(rng.choice(self.updates, p=w / w.sum()))

    def state(self) -> dict:
        return {"updates": list(self.updates), "results": {k: list(v) for k, v in self.results.items()}}

    def load_state(self, state: dict) -> None:
        self.updates = [u for u in state["updates"] if self.path(u).exists()]
        self.results = {int(k): list(v) for k, v in state["results"].items()}
