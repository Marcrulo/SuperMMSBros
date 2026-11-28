"""Training settings (docs/specs/trained-cpu.md#training-python-side)."""
from pathlib import Path

ROOT = Path(__file__).resolve().parent
GAME_DIR = ROOT.parent / "super-mms-bros"
RUNS_DIR = ROOT / "runs"
MODELS_DIR = GAME_DIR / "ai" / "models"
GODOT = "godot"

# Must match the game (AgentObservation.SIZE, AgentGamepad.ACTIONS, the info row).
OBS_SIZE = 229
OBS_V1_SIZE = 143  # the Casper-only observation (models from before the all-character one)
ACTIONS = 45
INFO_SIZE = 8
TICKS_PER_ACTION = 4
MAX_TICKS = 18000  # 5 minutes

ACTOR_HIDDEN = (128, 128)
CRITIC_HIDDEN = (256, 256)

# Runners: processes x matches per process.
WORKERS = 5
MATCHES_PER_WORKER = 4
BASE_PORT = 9100

# PPO
ROLLOUT_STEPS = 256          # decisions per match per update
GAMMA = 0.995
GAE_LAMBDA = 0.95
LEARNING_RATE = 2.5e-4
CLIP = 0.2
EPOCHS = 4
MINIBATCHES = 8
ENTROPY_COEF = 0.01
VALUE_COEF = 0.5
MAX_GRAD_NORM = 0.5

# Self-play
SELF_PLAY_FRACTION = 0.5     # matches where P2 is the learner too
DUMMY_FRACTION = 0.05        # matches where P2 is the do-nothing dummy (finish off idle players)
POOL_EVERY = 50              # updates between pool snapshots
SAVE_EVERY = 10              # updates between latest.pt saves
POOL_RECENT_WEIGHT = 2.0     # newer snapshots are picked more often

# Rewards (per decision)
REWARD = {
    "damage_dealt": 0.02,     # per % (more than taken: attacking pays)
    "damage_taken": -0.01,    # per %
    "ko": 1.0,
    "stock_lost": -1.0,
    "win": 2.0,
    "loss": -2.0,
    "alive_penalty": -0.003,  # per decision while the opponent still has stocks (5 min: -13.5)
    "timeout": -3.0,
}

# Character curriculum: phase -> characters both sides are drawn from (ids, roster order).
ROSTER = ["slot_01", "slot_02", "slot_03", "slot_04", "slot_05", "slot_06", "slot_07",
          "slot_08", "slot_09", "slot_10", "slot_11", "slot_12", "slot_13", "slot_14"]
CASPER = ROSTER.index("slot_08")
CURRICULUM = [
    {"name": "casper", "characters": [CASPER]},
    # Next (`--phase 1`), once Casper plays well: every character on both sides.
    {"name": "all", "characters": list(range(len(ROSTER)))},
]
