"""Writes the tiny model fixture the game's AgentPolicy test checks against."""
import json
import sys

import torch

from model import ActorCritic, actor_to_json

torch.manual_seed(1)
model = ActorCritic(obs_size=6, actions=4, hidden=(5, 3), critic_hidden=(4,))
for p in model.actor.parameters():
    torch.nn.init.uniform_(p, -1.0, 1.0)
obs = torch.tensor([0.5, -1.0, 0.25, 2.0, 0.0, -0.75])
data = actor_to_json(model, compact=False)
data["test_input"] = obs.tolist()
data["test_scores"] = model.logits(obs).tolist()
with open(sys.argv[1], "w") as f:
    json.dump(data, f, indent=1)
# The same model in the compact (base64) form the exported levels use.
compact = actor_to_json(model)
compact["test_input"] = data["test_input"]
compact["test_scores"] = data["test_scores"]
with open(sys.argv[1].replace(".json", "_b64.json"), "w") as f:
    json.dump(compact, f, indent=1)
