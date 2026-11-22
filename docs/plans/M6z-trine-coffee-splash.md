# M6z — Trine's coffee splash (up special) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this
> plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Trine's up special becomes a coffee splash above her head: an anti-air hit with no lift,
usable on the ground and in the air.

**Architecture:** A new `SplashAbility` + `SplashData` in `characters/trine/`, like Pia's banner: it
picks its own phase `coffee_splash` for the up special (so the shared launch never runs), gives it
the move's own frames and hitbox, and draws the splash in `draw()`. Her own 4-drawing strip
`fighter_coffee_splash.png` comes from `tools/sprites/characters/trine.py`. No shared files change.

**Tech Stack:** Godot 4.7, GDScript, GUT; Python sprite generator.

**Spec:** `docs/specs/characters/trine.md#trine--coffee-splash` and its look entry.

## Global Constraints

- Work only in `../SuperMMSBros-trine` on `char/trine`; only Trine's files.
  `tests/test_character_split.gd` stays green.
- 8 / 6 / 14 frames; hitbox (0, −46) 32×24, damage 8, base 140, growth 0.9, 85°, AWAY.
- No lift, no `HELPLESS`; once per stay in the air.

## Review Focus

- Used in the air: no upward speed at any point; afterwards she's in `AIR`, not `HELPLESS`.
- Used twice in one air stay: the second press does nothing.
- Landing mid-move: she finishes standing; the up special is available again afterwards.
- A fighter beside her (not above) is not hit.
- Hit mid-move: it ends (normal hit behaviour), nothing lingers.

---

### Task 1: Data, phase and hit (tests first)

**Files:** Create `characters/trine/splash_data.gd`, `splash_ability.gd`, `moves/splash.tres`,
`moves/up_special.tres`; modify `moves/moveset.tres`; test `tests/test_trine_splash.gd`; update the
"up_special stays default" lists in `tests/test_trine_ipad.gd` and `test_trine_specials.gd`.

- [ ] Tests: data matches the spec; ground use → phase `coffee_splash`, 28 frames, never rises;
  air use → velocity.y never < 0 from the move, ends in `AIR`; second air press does nothing; a
  fighter above on frame 9 is hit (8 %), one beside her isn't; landing mid-move finishes standing.
- [ ] Run, see them fail; implement; run the full suite green.

### Task 2: Drawings and the splash

**Files:** `tools/sprites/characters/trine.py` (mug looks "fling"/"empty", the strip, written in
`extra_files`), `splash_ability.gd` (`strip()`, `splash_frame()`, `draw()`); test the frame map.

- [ ] Test `SplashAbility.splash_frame(ticks)` = 0 on 1–8, 1 on 9–11, 2 on 12–18, 3 on 19–28.
- [ ] Regenerate slot_03, check every drawing, republish the Sprites artifact.
- [ ] Commit (`Trine: coffee splash up special`), push.
