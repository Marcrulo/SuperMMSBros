# M7 Match Flow Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this
> plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Matches start with 3 · 2 · 1 · FIGHT! (camera on P1, P2, then normal), end with GAME!
when one fighter is left, and go to a Smash-style result screen: the winner in a spotlight, the
loser(s) on the dark sideline.

**Architecture:** The Match gains phases (`COUNTDOWN`, `PLAYING`, `ENDED`), a win check and two
signals; everything else is presentation that reads them: the HUD (countdown/GAME! text and
announcer calls, then the switch to the result screen), the camera (countdown close-ups) and a new
`ui/results.tscn` scene that reads `Game.last_result`.

**Tech Stack:** Godot 4.7, GDScript, GUT tests, ffmpeg (audio cuts via `tools/prepare_music.py`).

**Spec:** `docs/specs/match-and-stage.md` (#phases, #countdown, #game, #result-screen, #camera),
`docs/specs/controls-and-display.md#text`.

Branch `feat/match-flow`, worktree `../SuperMMSBros-matchflow`. Not a character branch: shared
files are fine here.

## Global Constraints

- 60 ticks/s; all timings in ticks (countdown 180 = 3 × 60, FIGHT! 60, GAME! → results 150).
- Presentation only reads: HUD, camera, results never change gameplay state.
- Ink Yugo is gitignored and may be missing: every text must still work (Permanent Marker then).
- Static typing, `class_name` on reusable types, tests first.

## Review Focus

1. Existing tests (≈35 files) build a Match and expect play from tick 0 → they set
   `countdown_ticks = 0` before `add_child`; the whole suite must stay green.
2. Both fighters lose their last stock on the same tick → `DRAW`, not a P1 or P2 win.
3. A KO'd fighter waiting to respawn still counts as "left" (stocks > 0) → no early end.
4. Pausing during the countdown or after GAME! → the pause menu doesn't open.
5. `Game.last_result` empty (results scene opened directly) → the screen shows a draw
   layout and doesn't crash.

---

### Task 1: Match phases, countdown and win condition

**Files:** Modify `match/match.gd`; Test `tests/test_match_flow.gd`; Modify every test file that
sets `_match.auto_step = false` (add `countdown_ticks = 0` next to it).

**Produces:**
- `enum Phase { COUNTDOWN, PLAYING, ENDED }`, `enum Result { P1_WIN, P2_WIN, DRAW, TIMEOUT }`
- `var phase: Phase`, `@export var countdown_ticks: int = 180`, `const COUNTDOWN_STEP := 60`
- `func countdown_value() -> int` (3/2/1 during COUNTDOWN, 0 after)
- `signal countdown_changed(value: int)`, `signal match_ended(result: Result)`
- `var result: Result`, `var winner_index: int` (−1 for a draw), `var knockout_order: Array[int]`
  (players in the order they lost their last stock)

Tests (with `countdown_ticks` left at 180 unless noted):
- `test_match_starts_in_countdown_at_3`, `test_countdown_counts_3_2_1_then_plays` (values at
  ticks 0, 60, 120, phase PLAYING at 180), `test_countdown_changed_emitted_3_2_1_0`
- `test_countdown_blocks_input` (a scripted right-press doesn't move P1 during the countdown)
- `test_zero_countdown_starts_playing`
- `test_last_stock_ends_match_with_winner`, `test_ended_match_stops_ticking`
- `test_both_last_stocks_same_tick_is_draw`, `test_waiting_respawn_still_counts`

### Task 2: Announcer calls and fonts (assets)

**Files:** Create `tools/gen_announcer_calls.py`; outputs `assets/sfx/announcer/{winner_is,three,
two,one,fight,game}.wav`; add `assets/fonts/permanent_marker.ttf` + `PERMANENT_MARKER_LICENSE.txt`;
credits in `assets/sfx/CREDITS.txt`.

Cut points in `~/Downloads/extra_announcer.mp3` (silencedetect −35 dB): winner_is 0.12–2.32,
three 2.87–3.84, two 4.16–5.21, one 5.56–6.74, fight 7.08–8.17; `game.mp3` whole. Same 50/80 ms
padding and `prepare_music.py --sfx` as `gen_announcer.py`.

### Task 3: BrushText

**Files:** Create `ui/brush_text.gd` (`class_name BrushText extends Control`); Test
`tests/test_brush_text.gd`.

**Produces:** `var text: String`, `var font_size: int`, `var color: Color`,
`var outline_color: Color`, `static func font_for(c: String) -> Font` (Ink for letters/space/,/.
when present, else Marker), `func text_width() -> float`; draws centred on its position with an
outline; `pivot_offset` at its centre so `scale` pops from the middle.

Tests: `test_digits_and_bang_use_marker`, `test_letters_use_ink_when_present`.

### Task 4: HUD countdown, GAME!, announcer, go to results

**Files:** Modify `ui/hud.gd`, `ui/pause_menu.gd`, `match/match.gd` (music stops on end),
`game/game.gd` (`RESULTS_PATH`, `last_result`); Create `match/match_result.gd`
(`class_name MatchResult extends RefCounted`: `result`, `winner_index`, `character_ids`,
`knockout_order`, `stage_id`); Test `tests/test_match_flow.gd` (HUD part).

Tests: `test_hud_shows_countdown_text` ("3" at tick 0, "FIGHT!" at 180, hidden at 240),
`test_hud_plays_announcer_calls` (`hud.last_call` = "three"… "fight", "game"),
`test_game_text_then_results` (after `match_ended`, "GAME!" shows; 150 HUD frames later
`Game.requested_scene == Game.RESULTS_PATH` and `Game.last_result.winner_index` is right),
`test_pause_blocked_outside_play`.

### Task 5: Camera countdown close-ups

**Files:** Modify `match/match_camera.gd`; Test `tests/test_match_camera.gd`.

**Produces:** `const CLOSE_ZOOM := 2.0`, `static func countdown_framing(match_node) -> Dictionary`
(or a target chooser used by `_process`): value 3 → P1 center at 2.0, 2 → P2, 1/0 → normal.
Glide speed ×2 during the countdown.

Tests: `test_countdown_3_frames_p1_close`, `test_countdown_2_frames_p2_close`,
`test_countdown_1_frames_normally`.

### Task 6: Result screen

**Files:** Create `ui/results.tscn`, `ui/results.gd` (`class_name Results extends Control`),
`ui/spotlight.gd` (draws cone, floor pool, confetti); Test `tests/test_results.gd`.

**Produces:** `var tick: int`, `func winner_preview() -> FighterPreview`,
`func loser_previews() -> Array[FighterPreview]`, `func choose(index: int)`, `selected`.
Sequence and positions exactly as the spec's table.

Tests: `test_winner_in_spotlight_losers_on_sideline` (positions, loser scale 0.5, dizzy, facing
−1), `test_sequence_name_appears_at_150`, `test_choices_appear_at_210_accept_skips`,
`test_restart_and_quit_go_to_scenes`, `test_draw_has_no_winner`, `test_empty_last_result_is_safe`.

### Task 7: Full suite, playtest, commit

- [ ] Run the full suite headless: exit code 0.
- [ ] Hand to the user to playtest (`godot --path ../SuperMMSBros-matchflow/super-mms-bros`).
- [ ] Commit on `feat/match-flow` (shared changes labelled in the message), push.
