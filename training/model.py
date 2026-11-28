"""The trained CPU's network (docs/specs/trained-cpu.md#policy).

The actor (exported to the game) is obs -> 128 -> 128 -> 45 with tanh; the critic (value, only
for training) is a separate, wider MLP.
"""
import base64
import json

import torch
from torch import nn

import config


def _mlp(sizes: list[int], out_gain: float) -> nn.Sequential:
    layers: list[nn.Module] = []
    for i in range(len(sizes) - 1):
        linear = nn.Linear(sizes[i], sizes[i + 1])
        last = i == len(sizes) - 2
        nn.init.orthogonal_(linear.weight, out_gain if last else 2 ** 0.5)
        nn.init.zeros_(linear.bias)
        layers.append(linear)
        if not last:
            layers.append(nn.Tanh())
    return nn.Sequential(*layers)


class ActorCritic(nn.Module):
    def __init__(self, obs_size: int = config.OBS_SIZE, actions: int = config.ACTIONS,
                 hidden: tuple[int, ...] = config.ACTOR_HIDDEN,
                 critic_hidden: tuple[int, ...] = config.CRITIC_HIDDEN):
        super().__init__()
        self.obs_size = obs_size
        self.actions = actions
        self.hidden = tuple(hidden)
        self.actor = _mlp([obs_size, *hidden, actions], 0.01)
        self.critic = _mlp([obs_size, *critic_hidden, 1], 1.0)

    def logits(self, obs: torch.Tensor) -> torch.Tensor:
        return self.actor(obs)

    def value(self, obs: torch.Tensor) -> torch.Tensor:
        return self.critic(obs).squeeze(-1)


def _b64(t: torch.Tensor) -> str:
    return base64.b64encode(t.detach().cpu().numpy().astype("<f4").tobytes()).decode("ascii")


def actor_to_json(model: ActorCritic, compact: bool = True) -> dict:
    """The actor's weights in the game's model format (row-major [out][in]): base64 little-endian
    float32 ("w64"/"b64"), or plain lists ("w"/"b") with compact=False."""
    layers = []
    for module in model.actor:
        if isinstance(module, nn.Linear):
            if compact:
                layers.append({"w64": _b64(module.weight.flatten()), "b64": _b64(module.bias)})
            else:
                layers.append({
                    "w": module.weight.detach().cpu().flatten().tolist(),
                    "b": module.bias.detach().cpu().tolist(),
                })
    return {
        "format": 1,
        "obs_size": model.obs_size,
        "hidden": list(model.hidden),
        "actions": model.actions,
        "activation": "tanh",
        "layers": layers,
    }


def write_actor(model: ActorCritic, path: str, extra: dict | None = None) -> None:
    data = actor_to_json(model)
    if extra:
        data.update(extra)
    with open(path, "w") as f:
        json.dump(data, f, separators=(",", ":"))
