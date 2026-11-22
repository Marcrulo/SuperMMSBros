# M6x — Pia floats like a balloon Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this
> plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Pia floats like a balloon (lower gravity, slow fall, more drift) and has 5 air jumps; on
each air jump she is drawn puffed up as a balloon (asked for by the user).

**Architecture:** Her own `characters/pia/stats.tres` (a copy of the defaults, the numbers in the
spec). A presentation-only `PuffAbility` + `PuffData` on her move set's own `ability` counts the
ticks since her last air jump and gives the `puff` strip through `strip()`. One shared change:
`FighterVisuals` asks the abilities for their strip in every state, not only during a move (the
existing `strip()` implementations already return [] outside their own phases).

**Tech Stack:** Godot 4.7, GDScript, GUT; Python sprite generator (`tools/sprites/characters/pia.py`).

**Spec:** `docs/specs/characters/pia.md#movement--a-balloon-floaty-with-many-jumps` and its
"Puffed up" look.

## Global Constraints

- Work only in `../SuperMMSBros-pia` on `char/pia`. The shared change goes in its own `shared:`
  commit; `tests/test_character_split.gd` must stay green.
- Presentation only reads: the puff never changes gameplay (the hurtbox stays the usual one).

## Review Focus

- A hit, an air attack, an air dodge, a ledge grab or landing mid-puff: back to the usual drawing.
- Respawn mid-puff: not puffed.
- A ground jump never puffs.

---

### Task 1: Her stats

- [ ] Test (`tests/test_pia_balloon.gd`): her fighter stats have the spec's numbers; 5 air jumps,
  a 6th press does nothing; she falls slower than the default.
- [ ] `characters/pia/stats.tres`; `character.tres` points at it. `test_menus.gd` no longer
  requires every character to use the default stats (shared test, `shared:` commit).

### Task 2: Puffing up

- [ ] Tests: drawing 0 / 1 / 2 / none over an air jump's rise and fall; a new air jump restarts
  it; a ground jump, landing, an attack and a respawn end it; `strip()` gives the `puff` strip
  only while puffed.
- [ ] `PuffData` + `PuffAbility`; `moveset.tres` gets `ability = puff.tres`.
- [ ] Shared: `FighterVisuals._draw()` asks `strip()` outside ATTACK too.

### Task 3: The drawings

- [ ] `tools/sprites/characters/pia.py`: a `puff` drawer and `fighter_puff.png` (3 drawings).
- [ ] Test: the strip is 3 drawings of 64×64; drawing 1 is wider than her `fall` drawing.
- [ ] Regenerate, `--import`, full test suite, rebuild + republish the Sprites artifact.
