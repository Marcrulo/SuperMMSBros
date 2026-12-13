# Trained CPU

The CPU opponent is a small neural network trained by reinforcement learning, playing against
copies of itself. It replaces the hand-written CPU of [cpu](cpu.md) as the game's CPU. Training
runs headless, outside the game, in Python; playing needs neither Python nor any plugin. The game
runs the network itself, in GDScript.

## Goals

- A CPU that plays the real game the way a player does: through a controller, from the snapshot
  only ([architecture](architecture.md) rules 4 and 5).
- One model for every character. Training starts with Casper vs Casper (default move set, no
  abilities) and adds the other characters later.
- Saved models at five strengths, levels 1 (weakest) to 5 (strongest).
- Three **difficulties** to pick in the menus (Easy, Medium, Hard): the same model, with
  handicaps added for the easier ones (see [Difficulty](#difficulty)).
- Training can be stopped at any moment (Ctrl+C) and resumed later without losing more than a few
  minutes of work.

Not goals (for now): learning from human play.

## How it fits together

```
training/ (Python, uv)                         super-mms-bros/ (Godot)
┌──────────────────────────┐   TCP, localhost  ┌───────────────────────────────────────┐
│ train.py: PPO, self-play │ ◄──observations── │ ai/training_runner.tscn (headless)    │
│ opponent pool, Elo       │ ───actions──────► │  K matches, each in its own SubViewport│
│ export.py → model JSON   │                   │  both fighters: AgentController(remote)│
└──────────────────────────┘                   └───────────────────────────────────────┘
          │ writes super-mms-bros/ai/models/level_N.json
          ▼
   normal game: P2 = AgentController(local) running AgentPolicy (an MLP in GDScript)
```

## Game state snapshot

`Match.get_state()` builds the `MatchSnapshot` described in
[architecture](architecture.md#game-state-snapshot) (`match/match_snapshot.gd`,
`match/fighter_snapshot.gd`). Each `FighterSnapshot` also carries `character_id`, `hitstun_frames`
(ticks of hitstun left) and `has_projectile`. The stage part carries the main platform's top
(`main_platform: Rect2`, zero height), the pass-through platform tops (`platforms`), the ledges
and the blast zone. `Match.step()` builds one snapshot per tick and passes it to every
controller's `get_input()`.

## Observation

`AgentObservation.build(snapshot, self_index) -> PackedFloat32Array` (`ai/agent_observation.gd`)
turns the snapshot into a fixed-length vector of numbers, seen from one fighter: **self first,
then the opponent**, so the same network can play either side. Positions are measured from the
main platform's center and divided by half its width (so the ledges are at ±1); speeds are
divided by 300 px/s; percent by 100; frames by 60 (capped at 2).

Per fighter (self, then the opponent):

| Feature | Size |
|---|---|
| position x, y | 2 |
| velocity x, y | 2 |
| facing | 1 |
| state, one-hot over `Fighter.State` | 20 |
| move in progress, one-hot over `AgentObservation.MOVES` (the 15 default moves and phases; one more slot = any other, e.g. an ability's phase) | 16 |
| state_frame / 60 | 1 |
| on_floor, up_special_available, air_dodge_available, has_projectile, intangible, invulnerable | 6 |
| jumps_left / 2, percent / 100, shield_health / shield_max, stocks / 3, hitstun_frames / 60 | 5 |
| character, one-hot over the roster order | 14 |

Then, shared:

| Feature | Size |
|---|---|
| opponent minus self: dx, dy | 2 |
| distance from self to the nearest ledge (x, y) | 2 |
| nearest projectile not owned by self: present, dx, dy, direction | 4 |
| match time: tick / max_ticks | 1 |

That is version 1 (`V1_SIZE` = 2 × 67 + 9 = 143, the Casper-only model). Version 2 appends what
the other characters bring, without naming any of them:

| Feature | Size |
|---|---|
| self's and the opponent's move, one-hot over 16 buckets by name hash (`String.hash()`), so an ability's own phases get an identity too | 2 × 16 |
| self's and the opponent's size (`size_scale − 1`), held, holding | 2 × 3 |
| the 4 entities nearest to self (a hand, a book, a puddle…): present, dx, dy, owned by self, kind one-hot over 8 buckets (hash of its script path) | 4 × 12 |

`AgentObservation.SIZE` = 229. The model file records its `obs_size`; a mismatch is refused with
an error. **Features are only ever appended**, never moved: `training/migrate.py` widens an older
model's first layer with zero weights for the new inputs, so it plays exactly as before and
training then teaches it to use them.

## Actions

Every **4 ticks** the agent picks one of **45 actions**: a direction (neutral, ←, →, ↑, ↓, ↖, ↗,
↙, ↘) × a button (none, attack, special, jump, shield). `AgentGamepad` (`ai/agent_gamepad.gd`)
turns the chosen action into a `FighterInput` every tick like a real gamepad would:

- the chosen direction and button are **held** for the 4 ticks;
- a `*_pressed` field is true only on the tick the button (or direction) goes down: when the
  previous action didn't hold it. Picking the same button twice in a row keeps holding it (a full
  jump, charging the neutral special); pressing again needs an action without it in between;
- `side_pressed` fires when a side goes down, so dashing (double tap) and rolls work.

## Policy (playing in the game)

The network is a multilayer perceptron (MLP): `SIZE` inputs → 128 → 128 → 45 action scores
(with tanh between layers). Training also learns a value head, which isn't exported.
`AgentPolicy` (`ai/agent_policy.gd`, a `RefCounted`) loads a model JSON file (`obs_size`,
`hidden`, `actions`, and the weight and bias arrays, row-major) and computes the action scores.

`AgentController` (`ai/agent_controller.gd`, a `Controller`) has two modes:

- **local:** every 4 ticks it builds the observation from the snapshot, runs the policy, and
  samples an action from the scores (softmax) with the Match's seeded RNG. Same seed + same inputs
  ⇒ same match.
- **remote** (training): it plays the action the training runner gives it.

## Levels and models

`super-mms-bros/ai/models/level_1.json` … `level_5.json`, committed to git (~220 KB each: the
weights are base64 little-endian float32, `w64`/`b64` per layer; plain `w`/`b` lists also load).
Each file also records its `level`, `run`, `update` and `rating`. `AgentController.model_path(level)` finds them. `--p2=cpu` (the default) plays the
level from `--level=N` (default 5); if that file is missing it falls back to the highest level
present, and with no model at all P2 is the dummy. `--p2=dummy` gives the do-nothing dummy. `--p2char=<name>` picks P2's character when the menus are
skipped (until other characters are trained, play Casper vs Casper:
`--stage=fc --char=casper --p2char=casper`).

For now every level is the same, the latest model (`uv run export.py --run all1 --same`); playing
every character matters more than difficulty steps. Later, levels can be picked by strength: every saved checkpoint gets an Elo rating from
matches against the pool (the untrained update-0 network is rated but never a level); level 5 is the strongest checkpoint, level 1 one that barely fights back,
and 2–4 sit evenly in between by Elo.

## Difficulty

The menus offer **Easy**, **Medium** and **Hard** ([menus](menus.md#players-and-cpus)). Hard is
the trained CPU as it is. Easy and Medium play the same model with **handicaps**, so they still
play the game properly (recover, shield, attack), only worse. Each is a `CpuDifficulty` resource
(`ai/difficulty/easy.tres`, `medium.tres`, `hard.tres`) that `AgentController` takes:

| Field | What it does | Easy | Medium | Hard |
|---|---|---|---|---|
| `reaction_ticks` | it decides from what the match looked like this many ticks ago (the observations of the last ticks are kept; early in a match, the oldest one there is) | 18 | 9 | 0 |
| `hesitate_chance` | at each decision (every 4 ticks), the chance it doesn't decide anew and keeps holding its last action | 0.35 | 0.15 | 0 |
| `temperature` | the scores are divided by it before the softmax: above 1 its choices are less sure, so it picks its less likely actions more often | 1.6 | 1.25 | 1 |

All the rolls use the Match's seeded RNG, so a match is still the same for the same seed and
inputs. The numbers are for tuning by playtest. The difficulty is chosen per CPU player; `--difficulty=easy|medium|hard` sets
both when starting from the command line. The model level (`--level=`) is separate:
every difficulty plays level 5 unless `--level` says otherwise.

## Training runner (Godot side)

`ai/training_runner.tscn` is run headless with `--fixed-fps 60` (each frame is one physics frame,
as fast as the CPU allows):

```bash
godot --headless --fixed-fps 60 --path super-mms-bros res://ai/training_runner.tscn -- --port=9100 --matches=4
```

- It connects to the trainer on `--port`, then builds `--matches` Matches, each inside its own
  `SubViewport` with its own 2D world, so their physics never meet. Matches have no countdown,
  `auto_step` off and `max_ticks` = 18000 (5 minutes), and both fighters play through remote
  `AgentController`s. The HUD, camera and music are left out.
- Every physics frame it sends one packet with, for every match and player, the observation and
  an info row, waits for the reply (one action per match and player, plus the characters for
  the next reset), then steps every match 4 ticks.
- A match that ended during those 4 ticks reports `done` with its final info, then resets with
  the characters from the reply and a new seed; the observation sent is the new match's.

Info row per player: own percent, own stocks, opponent percent, opponent stocks, done (0/1),
result from this player's view (1 win, −1 loss, 0 draw/timeout/not done), timeout (0/1), tick.

The wire format is little-endian: Godot → Python `int32 n` then `n` float32s; Python → Godot
`int32 n` then `n` int32s.

## Training (Python side)

`training/` is a uv project (`uv run train.py`). It starts W Godot runner processes (default 5,
leaving one core free), each running K matches, and trains with PPO (proximal policy
optimisation) on the GPU.

**Self-play.** In each match, P1 is always the learner. P2 is the learner too (half the
matches; both sides' experience is used) or a frozen older version from the **opponent pool**
(most of the other half, only P1's experience is used), or, in 5% of matches, the do-nothing
dummy, so it also learns to finish off a player who stands still. A snapshot of the learner joins the pool every
50 updates. Pool opponents are picked weighted towards recent ones and ones the learner still loses
to.

**Reward** (per decision, from the info rows; numbers in `training/config.py`):

| Event | Reward |
|---|---|
| damage dealt / taken | +0.02 / −0.01 per % (attacking pays more than it risks) |
| KO of the opponent / own stock lost (including falling off) | +1 / −1 |
| match won / lost | +2 / −2 |
| opponent still alive: every decision | −0.003 (a full 5-minute match: −13.5) |
| timeout | −3 (worse than a loss for both) |

The time penalty and the timeout penalty push the agent to finish matches instead of stalling. A
loser also pays the time penalty for the rest of the 5 minutes when the match ends, so losing
quickly (jumping off) is never a way out of the penalty; only winning quickly is.

**Characters.** A curriculum in `config.py` (`--phase N`): phase 0 Casper vs Casper (run
`casper1`); phase 1 every character on both sides, each match drawn at random (run `all1`, started
from `casper1` with `migrate.py`).

**When a character changes** (new moves, new numbers, a new ability): nothing in the trainer names
a character, so just keep training (`uv run train.py --run all1 --phase 1`); the model adapts to
the new behaviour. If the change needs something the observation doesn't show, append features
(bump `SIZE`, `config.OBS_SIZE`), then `migrate.py` into a new run. A new character: add it to the
roster and `config.ROSTER`; the character one-hot has 14 slots, so a 15th character means
appending a second character one-hot block (again append-only).

**Saving.** Every 10 updates (and on Ctrl+C) it saves `training/runs/<name>/latest.pt` (model,
optimiser, pool, Elo, step counts) and keeps every pool snapshot as
`training/runs/<name>/pool/<update>.pt`. `uv run train.py --run <name>` resumes. Runs are
gitignored. `uv run export.py --run <name>` rates the pool (Elo), picks the five levels and
writes the model JSON files into the game.

Progress is printed and logged to `training/runs/<name>/log.csv`: updates, steps, mean episode
length, win rate against the pool and in self-play, KOs and stocks lost per match, timeouts.
Every pool snapshot also adds rows to `characters.csv`: per character, the learner's recent
games, win and loss rate and match length — the place to see which characters it plays badly
(e.g. after a character changed).

## Balance report

Training doubles as a balance check; it only watches, nothing on the fighters changes. With
`--stats=<file>`, each runner's `MatchStats` (`ai/match_stats.gd`) appends one JSON line per
finished match to `training/runs/<run>/stats_<worker>.jsonl`: both characters, the winner,
timeout, ticks, stocks left, self-destructs, and per fighter and move: uses (the move or phase
started), hits, damage (the victim's % rise) and KOs (credited to the last move that hit the
victim within 300 ticks, otherwise a self-destruct).

`uv run balance.py --run all1` reads the most recent 3000 matches and writes
`runs/<run>/balance.md`: per character the win rate with a 95 % interval (**strong**/**weak** when
it lies clearly above/below 50 %, from 30 games), damage, KOs and self-destructs per game; a
matchup table; and per move uses per game, hit rate, damage per hit, KOs per 100 uses and share of
the character's KOs, with **high**/**low** when a move's KO rate is ≥ 3× / ≤ ⅓ of the median for
that move across characters. It measures the CPU playing each character, so a character can also
look weak because the network plays it badly so far; compare reports over time.

## Testing

GUT (game side): snapshot contents and no node references; controllers receive the snapshot;
`max_ticks` ends a match as `TIMEOUT`; observation size, normalisation and self/opponent order;
gamepad press/hold rules; policy output equals a reference computed in Python for a tiny fixture
model; a local `AgentController` match is repeatable with a fixed seed; P2 defaults to the
trained CPU when a model exists. Python: wire format round trip; reward for a sequence of info
rows; a short smoke training run against one runner.
