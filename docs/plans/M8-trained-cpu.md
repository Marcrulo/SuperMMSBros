# M8 — Trained CPU Implementation Plan

> Executed natively (Claude implements every task in this session). Steps use checkboxes.

**Goal:** A CPU opponent that is a neural network trained by PPO self-play, headless, with five
saved strength levels; the strongest plays P2 by default.

**Architecture:** The game gets a snapshot (`Match.get_state()`), an observation builder, a virtual
gamepad and an `AgentController` that runs an MLP in GDScript. A headless training runner scene
hosts several matches (each in its own SubViewport world) and talks to a Python PPO trainer over
localhost TCP.

**Tech Stack:** Godot 4.7 / GDScript, GUT; Python 3.13, uv, PyTorch (CUDA).

**Spec:** `docs/specs/trained-cpu.md` (plus `architecture.md` for the snapshot and the options).

Branch `feat/trained-cpu`, worktree `../SuperMMSBros-trained-cpu`. Commit after each task.

## Global Constraints

- 60 ticks/s; decisions every 4 ticks; 45 actions; observation size 143; MLP 143→128→128→45 (tanh).
- Training matches: no countdown, `max_ticks` 18000 (5 min), timeout = `Result.TIMEOUT`.
- Controllers decide from the snapshot only; sampling uses the Match's RNG.
- Models: `super-mms-bros/ai/models/level_1.json` … `level_5.json`. No menu changes.
- `--p2=cpu` (default) / `--p2=dummy`; `--level=N` (default 5); `--p1=cpu` works too.
- Training state saved every 10 updates and on Ctrl+C; resumable.

## Review Focus

- No model files present → P2 is the dummy, the game still starts (test in Task 5).
- A model whose `obs_size` doesn't match → refused with an error, P2 falls back to dummy (Task 5).
- A match ending in the middle of a 4-tick chunk → no extra steps on the ended match; it resets
  with the new characters (Task 6, checked by the Python smoke test).
- Both players picking the same button repeatedly → held, not re-pressed (Task 3 test).
- Training killed with Ctrl+C mid-update → `latest.pt` still loads (Task 8 smoke test).

---

### Task 1: Snapshot and controllers get it

**Files:** Create `match/match_snapshot.gd`, `match/fighter_snapshot.gd`. Modify `match/match.gd`,
`fighter/fighter.gd` (a `hitstun_frames_left()` getter), `controllers/controller.gd` doc.
Test: `tests/test_match_snapshot.gd`.

**Produces:** `Match.get_state() -> MatchSnapshot` with `tick, phase, max_ticks, main_platform: Rect2,
platforms: Array[Rect2], ledges: Array[Vector2]` (+`ledge_sides`), `blast_zone, fighters:
Array[FighterSnapshot], projectiles: Array[Dictionary]` (`owner, position, direction`).
`FighterSnapshot` fields as in the spec plus `character_id, hitstun_frames, has_projectile,
shield_max`. `Match.max_ticks: int` (0 = none) → `TIMEOUT`.

- [ ] Tests: fighters' fields equal fighter values; snapshot holds no Object/Node references
  (walk properties); a ScriptedController subclass records it received a `MatchSnapshot`;
  `max_ticks = 10` → after 10 steps `phase == ENDED`, `result == TIMEOUT`.
- [ ] Implement; run the suite.

### Task 2: Observation

**Files:** Create `ai/agent_observation.gd` (`class_name AgentObservation`). Test `tests/test_agent_observation.gd`.

**Produces:** `const SIZE := 143`, `const MOVES: Array[StringName]`,
`static func build(state: MatchSnapshot, self_index: int) -> PackedFloat32Array`.

- [ ] Tests: size 143; self block first (P1 vs P2 views swap blocks); x at the right ledge = 1.0;
  state one-hot has exactly one 1; character one-hot at the roster index.
- [ ] Implement; run.

### Task 3: Virtual gamepad

**Files:** Create `ai/agent_gamepad.gd` (`AgentGamepad`). Test `tests/test_agent_gamepad.gd`.

**Produces:** `const ACTIONS := 45`, `const TICKS_PER_ACTION := 4`,
`func set_action(a: int) -> void`, `func next_input() -> FighterInput`, `func reset()`.
Action index = `direction * 5 + button`; directions `[none, L, R, U, D, UL, UR, DL, DR]`,
buttons `[none, attack, special, jump, shield]`.

- [ ] Tests: attack action → `attack_pressed` only on the first tick, held state for the next;
  same action twice → no second press; none-then-attack → pressed again; right → `move_x 1`,
  `side_pressed 1` once; down → `down_pressed` once and `down_held`; shield → `shield_pressed` once.
- [ ] Implement; run.

### Task 4: Policy (MLP in GDScript)

**Files:** Create `ai/agent_policy.gd` (`AgentPolicy`), `tests/fixtures/tiny_policy.json`
(made by `training/make_fixture.py`, includes expected scores for one input). Test `tests/test_agent_policy.gd`.

**Produces:** `static func load_file(path: String) -> AgentPolicy` (null + `push_error` on
failure/mismatch), `func scores(obs: PackedFloat32Array) -> PackedFloat32Array`,
`var obs_size: int`.

- [ ] Tests: fixture scores match expected within 1e-4; a file with the wrong `obs_size` against
  `AgentObservation.SIZE` → `load_model()` null; time of one 143→128→128→45 forward printed (< 5 ms).
- [ ] Implement; run.

### Task 5: AgentController and the options

**Files:** Create `ai/agent_controller.gd`. Modify `match/match.gd` (controllers from
`--p1/--p2/--level`, `--autoquit`, `--speed`, `--max-ticks`). Test `tests/test_agent_controller.gd`.

**Produces:** `AgentController.new(player_index: int, policy: AgentPolicy, rng: RandomNumberGenerator)`
local; `AgentController.remote(player_index)` with `var next_action: int`;
`static func model_path(level: int) -> String` ("" if none); `static func for_option(...)`.

- [ ] Tests: local agent vs local agent, same seed twice → identical snapshots every tick for 600
  ticks; it only changes action every 4 ticks; `model_path` falls back to the highest present
  level, "" when none; Match picks dummy when no model.
- [ ] Implement; run full suite.

### Task 6: Training runner

**Files:** Create `ai/training_runner.gd`, `ai/training_runner.tscn`.

- [ ] Implements the spec's runner: SubViewport per match (own_world_2d), Match without HUD/camera/
  music, remote agents, wire format, auto-reset with characters from the reply.
- [ ] Verified by Task 7's Python smoke test (two runners, random actions, episodes end).

### Task 7: Python environment

**Files:** `training/pyproject.toml`, `training/godot_env.py`, `training/rewards.py`,
`training/config.py`, `training/tests/test_env.py`, `.gitignore` (`training/runs/`, `.venv`).

- [ ] pytest: wire round trip; reward for a KO / damage / timeout sequence; smoke: launch 1 runner
  with 2 matches, random actions for 3000 decisions, at least one `done`; measure decisions/s.

### Task 8: PPO trainer, self-play, pool, saving

**Files:** `training/model.py`, `training/train.py`, `training/pool.py`.

- [ ] Smoke run for 3 updates, Ctrl+C, resume from `latest.pt`.
- [ ] Start the real run (Casper vs Casper) in the background.

### Task 9: Export and levels

**Files:** `training/export.py`, `training/elo.py`, `super-mms-bros/ai/models/*.json`.

- [ ] Rate pool snapshots, write five levels; play-check a headless `--p1=cpu --autoquit` match.
- [ ] Update `architecture.md` options, `cpu.md`, `roadmap.md`, `CLAUDE.md` commands.
