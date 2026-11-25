# Match and Stage

The rules of a match, its flow from countdown to result, the stages and the camera.

## Match format

- 1v1: P1 (default: human) vs P2 (default: CPU).
- 3 stocks each, damage % (see [moves](moves.md#damage--and-knockback)), no time limit.
- Last fighter with stocks left wins. If both lose their last stock on the same tick, it's a draw.

## Phases

| Phase | What happens |
|---|---|
| `COUNTDOWN` | 180 ticks: "3", "2", "1" for 60 ticks each (see [Countdown](#countdown)). Controllers are asked for input but fighters receive empty input. |
| `PLAYING` | Normal play. The HUD shows "FIGHT!" for the first 60 ticks. |
| `ENDED` | The tick loop stops; fighters freeze where they are. "GAME!", then the result screen (see [Game!](#game)). |

`Match.countdown_ticks` (default 180) is the countdown's length; 0 starts a match straight in
`PLAYING` (tests set it, so their first tick is already play). `Match.countdown_value()` is 3, 2
or 1 during the countdown (3 for its first 60 ticks) and 0 after. The Match emits
`countdown_changed(value)` when the value changes, including `0` on the tick play starts, and
`match_ended(result)` when it ends.

## Countdown

As in Smash, every match opens with **3 · 2 · 1 · FIGHT!**:

| Value | Ticks | Camera | Text | Voice |
|---|---|---|---|---|
| 3 | 0–59 | close on P1 | "3" | "Three" |
| 2 | 60–119 | glides to close on P2 | "2" | "Two" |
| 1 | 120–179 | glides back to the normal framing | "1" | "One" |
| FIGHT! | 180–239 (`PLAYING`) | normal | "FIGHT!" | "Fight!" |

- **Text:** big, centred on (240, 78) (above the close-up fighter), in the brush fonts (see [controls & display](controls-and-display.md#text)):
  letters in Ink Yugo, digits and "!" in Permanent Marker. White `#f4f4f4` with a dark `#1a1c2c`
  outline. Each one pops in (from 1.6× to 1× in 8 frames) and fades out over its last 10 frames.
  The numbers are 64 px, "FIGHT!" 48 px.
- **Voice:** the announcer's clips (from the user's countdown recording) `assets/sfx/announcer/three.wav`, `two.wav`, `one.wav`,
  `fight.wav` (cut from the user's recording by `tools/gen_announcer_calls.py`), each played when
  its value starts, on the `SFX` bus.
- **Camera "close on":** the fighter's center at zoom 2.0 (clamped to the camera bounds like the
  normal framing), gliding 2× as fast as normal play so each move fits in its second. The first
  frame jumps straight to P1.
- The pause menu can't open during the countdown or after the match has ended.


Pausing is not a phase: it stops the whole scene tree (see [Pause](#pause)).

## KOs, stocks and respawn

Checked every tick after hits are resolved (see [architecture](architecture.md)):

1. A fighter not in `KO` whose **center** is outside the stage's blast zone rectangle is KO'd:
   `stocks −= 1`, state `KO`, velocity zero, hidden, collision off. Its projectile and hand disappear. The
   Match emits `fighter_ko(index)`.
2. If that fighter still has stocks, it respawns **60 ticks** later at its own spawn point: facing
   its starting direction, velocity zero, state `IDLE`, **0 %**, jumps and up special restored,
   full shield, collision on, **120 ticks of invulnerability**. The Match emits
   `fighter_respawned(index)`.
3. Invulnerable fighters can't be hit. They can attack normally.
4. A fighter with no stocks left stays `KO` (until the win condition in M7 ends the match).

### KO blast

Presentation only (`match/ko_blast.gd`, spawned by `match/ko_effects.gd` on `fighter_ko`): the
fighter is destroyed in a smash-style explosion where it left the screen. It changes nothing in
the game.

- **Where:** the KO'd fighter's center, pulled inside the camera's visible view (4 px in from
  its edge), so the blast always starts on screen at the edge the fighter flew out of.
- **Which way:** from there toward the stage focus (240, 160): the blast shoots back across the
  screen, into the stage.
- **How long:** 50 ticks, counted on the Match's `stepped` (so it freezes with pause and speeds up
  with `--speed`).
- **What it looks like:** an explosion bursting out of the edge, not a beam. Hard-edged
  polygons, no smoothing; colors are the player color (`Hud.PLAYER_COLORS`), white, a hot yellow
  `#ffcd75` and smoke `#333c57`. Layers, back to front:
  - **rays:** 16 spikes fanned within ±75° of the direction (the long ones near the middle),
    each a triangle 26 px wide at the origin, 110–340 px long; player color with a white core
    (45 % width, 70 % length). They shoot out over the first 4 ticks, flicker (each one's length
    jitters ±15 %, new every 2 ticks), then shrink to nothing by tick 30;
  - **shockwaves:** two rings at the origin, white then (3 ticks later) the lightened player
    color, growing from 10 to 150 px radius over 20 ticks, 7 px thick, thinning and fading;
  - **fireballs:** 14 overlapping puffs placed in a ±65° fan 0–70 px from the origin, each
    starting 0–6 ticks late, growing to 22–44 px radius over 5 ticks and drifting outward 1.2 px
    per tick. Each one cools as it ages: white (its first 3 ticks), yellow (to 7), player color
    lightened 30 % (to 13), player color (to 19), then smoke that fades and shrinks to half until
    its tick 40 (smoke drawn under the hot ones);
  - **core:** a white-hot disc (radius 40, shrinking) over the fireballs' middle for 12 ticks,
    yellow in its second half;
  - **debris:** 24 sparks (4 px thick) flying out within ±70° of the direction at 4–10 px per
    tick, slowing to 90 % speed each tick, white or lightened player color, gone by tick 32;
  - **flash:** ticks 0–4, a white 14-point star (outer radius 70 → 100, inner half that) round a
    white disc, shrinking away after tick 2.
  All its randomness comes from the effect's own generator, seeded with the tick and the player
  index, never the Match's RNG.
- **Camera shake:** the camera shakes for 24 ticks, ±8 px at the start and fading to 0 (only its
  `offset`; the framing itself is unchanged).

## Win condition

After KOs are processed, count fighters with `stocks > 0` (a KO'd fighter waiting to respawn
counts):

- **One left:** that fighter wins.
- **None left:** draw.
- If `--max-ticks=N` is set and the tick counter reaches N during `PLAYING`: timeout.

The phase becomes `ENDED` and the Match emits `match_ended(result)`, where `result` is one of
`P1_WIN`, `P2_WIN`, `DRAW`, `TIMEOUT`.

## Reset

`Match.reset(seed: int = -1)` returns everything to the start of a match without reloading the
scene:

- tick counter 0, phase `COUNTDOWN`;
- RNG seeded with `seed` (or a new random seed if −1, or the `--seed` value if given); the seed
  is printed;
- every fighter at its spawn point: starting facing, velocity zero, state `IDLE`, 3 stocks, 0 %,
  full shield, jumps restored, no invulnerability, no timers, collision mask restored, visible;
- no projectiles and no summoned hands;
- every controller's `reset()` is called;
- the Match emits `match_reset`.

The Match calls `reset()` in `_ready()`. The Restart buttons call it too, and so will AI training
later (one training game = one reset).

## Pause

- The `pause` action (Esc / gamepad Start) during the match pauses the game with
  `get_tree().paused = true` and shows the pause menu (`ui/pause_menu.tscn`, a `CanvasLayer` over
  the HUD): the game dimmed behind a dark see-through overlay, **PAUSED**, three choices,
  **CONTINUE**, **RESTART** and **QUIT** (CONTINUE highlighted when it opens), and along the bottom of the
  panel two small mouse icon buttons, **music** and **sound effects**.
- Up / down (`ui_up` / `ui_down`: W/S, arrows) move the highlight, no wrapping: down from QUIT goes
  on to the **music** button, then left / right switch between it and the **sound effects** button
  and up goes back to QUIT; a highlighted button gets a red border. `ui_accept` (J,
  Space, Enter) chooses (on a mute button: toggles it, silently).
- **Mouse:** hovering a choice highlights it and clicking it chooses it; the mute buttons are clicked.
- **Shortcuts:** `R` restarts and `Q` quits at once while the menu is open (not shown on screen).
- The highlighted choice is drawn in white on a red bar (#b13e53), the
  others in grey. Moving plays `menu_move`, choosing `menu_confirm`.
- **CONTINUE**, `pause` again or `ui_cancel` (Esc, L) unpauses and hides the menu.
- **RESTART** unpauses and starts the same match over: same characters, stage and command-line
  options, a fresh match (`Game.go_to(Game.MATCH_PATH)` loads the match scene again).
- **QUIT** unpauses and goes back to the **character select** (`Game.go_to()`), ending the match.
- The **music** / **sound effects** buttons (mouse click) mute or unmute the `Music` / `SFX`
  audio bus (`Game.music_muted`, `Game.sfx_muted`): all music, or all sound effects (fight and
  menu sounds). They show pixel icons, 18×12 (`assets/ui/`, made by `tools/gen_ui_icons.py`):
  a white speaker with a music note (`icon_music`) / with a comic "bang" burst, white spikes round
  a yellow middle (`icon_sfx`); muted, the same icon dimmed with a red cross over it
  (`icon_*_off`) on a darker button. Hovering shows a tooltip ("Music", "Sound effects"). Clicking
  them makes no sound. The menu stays open. They take no Godot focus; the menu keeps its own highlight (above). The mute choices apply only in
  the match, never on the select screens ([menus](menus.md#sound)). The choice
  is saved in `user://settings.cfg` and loaded when the game starts.
- The Match is pausable (it stops ticking, and its music pauses). The pause menu uses
  `PROCESS_MODE_ALWAYS`, so it hears `pause` both when the game runs and while it's paused; the
  Game autoload's menu sounds use it too, so they play while paused.

## Game!

When the match ends the fight freezes where it is, the stage music stops, and **"GAME!"** (64 px,
the countdown's look) slams in over it with the announcer's `game.wav` (the user's
recording). 150 ticks later the game goes to the result screen. The HUD counts those ticks; it
stores the result in `Game.last_result` first (`MatchResult`: the result, the winner's player
index or −1, each player's character id, and the order players were knocked out of the match).

## Result screen

`ui/results.tscn`, its own screen (like the select screens). As in Smash, but with no stats
panel: the winner alone in a spotlight, the loser(s) left in the dark on the sideline.

```
 ┌────────────────────────────────────────────────┐
 │            \  (light cone)  /                  │  the stage's background,
 │             \              /       sideline    │  darkened to 25 %
 │        AND THE WINNER IS…                      │
 │               \   ✦  ✧   /           ▒▒  ▒▒    │  loser(s): half size,
 │                \ (WINNER)/           ▒▒  ▒▒    │  dimmed, grey, dizzy,
 │              signature move          (@) (@)   │  facing the winner
 │        ░░░░░░░ lit floor ░░░░░░░    ▔▔▔▔▔▔▔▔   │
 │               C A S P E R !                    │
 │                         RESTART   QUIT         │
 └────────────────────────────────────────────────┘
```

**Scene, in screen px (480×270):** the match stage's background image, darkened to 25 %. The
**spotlight** comes from above the top edge: a cone of soft white light widening down to a lit
ellipse on the floor (center (180, 214), 120×22). The **winner** stands in it, drawn big
(`FighterPreview`, 2×) at (180, 214). The **sideline** is on the right, in the dark: each loser
at half size, tinted dark grey-blue (`#4a5370` modulate), facing the winner, in the looping `dizzy`
animation with three little yellow stars circling over its head, standing on a dim strip of
floor at y 214 from x 330; several losers stand side by
side, 44 px apart (the last one knocked out nearest the light).

**Sequence** (ticks from the screen opening, counted in `_physics_process`):

| Tick | What happens |
|---|---|
| 0 | Dark scene, the losers on the sideline, the spotlight off. "AND THE WINNER IS..." (Ink, 24 px) fades in at the top over 20 ticks; the announcer's `winner_is.wav`. The winner music (`assets/music/results.ogg`) starts and loops for as long as the screen is open. |
| 40 | The spotlight switches on with a thump (`land.wav`): a short flicker (on 3, off 3, on), lighting an empty floor. |
| 135 | The winner drops into the light from above the screen (`fall` drawings), landing on tick 150 (`land.wav`). |
| 150 | The winner's name slams in under the light (Ink letters, "!" in Marker, 40 px; from 2× to 1× in 8 ticks) in the winner's player color, and the announcer says the name (the character select's clip). Confetti starts falling through the light in the player's color and white. The winner plays their signature move (`CharacterData.select_pose`, as on the character select), then idles. |
| 210 | **RESTART** and **QUIT** fade in, bottom right; RESTART highlighted. |

- **Choices:** like the pause menu: left/right (`ui_left`/`ui_right`) move the highlight (white
  on the red `#b13e53` bar, the other grey), `ui_accept` chooses, the mouse hovers and clicks;
  `R` and `Q` are shortcuts. `menu_move` / `menu_confirm` sounds. RESTART plays the same match
  again (`Game.go_to(Game.MATCH_PATH)`), QUIT goes to the character select. Before tick 210 a
  press of `ui_accept` skips straight to tick 210.
- **Draw:** "AND THE WINNER IS..." is replaced by "DRAW" (no voice); the spotlight lights an
  empty floor; both fighters stand on the sideline.
- With `--autoquit`, the game prints the result line and quits instead of showing this screen (see
  [architecture](architecture.md#command-line-options)).
- Presentation only: it reads `Game.last_result` and changes nothing else.

## HUD

- **Player cards:** one 96×30 card per fighter along the bottom of the screen, 6 px from the
  bottom edge, P1 left of center and P2 right, 16 px apart. Each card shows:
  - a **slanted body**: a parallelogram (top edge 7 px right of the bottom) from y 1 to 30, dark
    `#1a1c2c`, slightly see-through, washed in the **player color** (P1 `#b13e53` red, P2
    `#3b5dc9` blue) fading out to the right, with faint slanted streaks, a bright top edge, a dark
    outline and a soft glow in the player color around it;
  - the **portrait** in a slanted **window** leaning like the card (x −1…27 at its bottom, y −10…29,
    so it sticks out above the card): the character's cut-out portrait (the one the select screens
    use) across its full width from the top, on a gradient in the player color, with a dark and a
    light border. A character without a portrait shows its fighter head (from the first `idle`
    drawing: frame pixels x 14–33, y 16–35; in a 64 px strip x 23–42, y 20–39), nearest-neighbor;
  - the **tag** (`P1`, `P2`) at 8 px on a small slanted badge in the player color, over the
    portrait's bottom-left corner;
  - the **damage %** in Permanent Marker, 19 px, with a 5 px dark outline, right of the portrait,
    as a whole number (`42%`), tinting from `#f4f4f4` white at 0 % toward `#f0524f` red at 150 %
    and above. A hit makes the number jump 2 px up for 6 frames.
  - one **stock icon** (8×8, the fighter's head in its player colors) per remaining stock, in a
    row above the card, starting at (40, −10), 10 px apart.
  - for a fighter with **stances** (Gitte): a 9×9 badge on the portrait's bottom-right corner
    (dark `#1a1c2c` square, 1 px border in the player color) with her current stance's sign drawn
    in lines in the stance's color ([Gitte](characters/gitte.md#stance-colors): `+` red, `−` blue,
    `÷` orange, `×` green): `+`, `−`, `÷` (a line and two dots) or `×`.
  - for a fighter with the **frenzy** (Sjippepigen): the frenzy meter, a 62×4 bar along the card's
    bottom at (30, 25) (`FrenzyBar`): dark `#1a1c2c`, filled from the left in her first rope color
    as the meter refills, flashing (lightened 60 %, 8 frames on, 8 off) when full (see
    [moves](characters/sjippepigen.md#sjippepigen--jump-ropes)).
- **Stage name:** the stage's name in the top-left corner for the first 3 seconds of a match.
- **Countdown and GAME!:** large text in the center (see [Countdown](#countdown), [Game!](#game)),
  drawn by `BrushText` (`ui/brush_text.gd`); the HUD also plays the announcer's calls.
- **Off-screen arrows:** when a fighter (not `KO`) is fully outside the visible screen, a small
  arrow in its color sits at the nearest screen edge, pointing toward it.
- The HUD is a `CanvasLayer`, so the camera's zoom doesn't affect it. It reads state and listens to
  Match signals (`match_reset`, `countdown_changed(value)`, `fighter_hit(index)`,
  `fighter_ko(index)`, `fighter_respawned(index)`, `match_ended(result)`). It changes nothing in the
  game except through the pause/result buttons.

## Stages

Six stages in v1. They share the Battlefield layout; each has its own name, background, platform
style and light. Each stage is a `StageData` resource in `stage/stages/` (id = file name):

| Id | Name | Background | Platform style | Haze | Light |
|---|---|---|---|---|---|
| `mms` | MMS | `mms.png` | school brick | cool (0.82, 0.87, 0.93) | white |
| `fc` | Frederiksborgcenteret | `fc.png` | modern | cool | white |
| `slot_sunset` | Frederiksborg Castle Sunset | `slot_sunset.png` | castle | warm (0.96, 0.80, 0.60) | warm (1.0, 0.85, 0.70) |
| `cafe_station` | Cafe Station | `cafe_station.png` | school brick | soft warm (0.96, 0.85, 0.72) | soft warm (1.0, 0.93, 0.84) |
| `lindevej` | Lindevej | `lindevej.png` | white plaster | cool | white |
| `cafe_slotsbio` | Cafe Slotsbio | `cafe_slotsbio.png` | yellow plaster | cool | white |

Each stage also has a looping music track (see [controls & display](controls-and-display.md#audio)).

`StageData` fields: `id`, `display_name`, `background` (texture), `style` (a `PlatformStyle`
resource), `haze_color`, `light_color`. The stage is chosen on the stage select (see [menus](menus.md)) or with
`--stage=<id>` (default `mms`). The stage's look is presentation only: every
stage plays identically.

### Layout: Battlefield

The world is in game pixels; at zoom 1 the camera shows 480×270. y grows downward. All values are
starting points, tuned in M9.

```
  y
 108                     [=====top=====]
 150       [====left====]               [====right====]
 192   P1 ▶  ███████████████████████████████████████████  ◀ P2
 208         ███████████████████████████████████████████
          x: 96                                          384
```

| Element | Type | Position |
|---|---|---|
| Main platform | solid (`stage_solid`) | x 96–384 (18 fighter widths), top at y 192; straight sides 16 px down, then an underside sloping 20 px in over 16 px (bottom x 116–364 at y 224) |
| Left platform | pass-through (`stage_platform`) | x 132–204, top at y 150 |
| Right platform | pass-through | x 276–348, top at y 150 |
| Top platform | pass-through | x 204–276, top at y 108 |
| Ledges | grabbable corners of the main platform | (96, 192) outward left, (384, 192) outward right |
| P1 spawn | point | (168, 192), facing right |
| P2 spawn | point | (312, 192), facing left |
| Blast zone | rectangle (fighter center must stay inside) | x −72…552, y −160…304 |
| Camera bounds | rectangle the camera never shows beyond | x −72…552, y −40…304 |

- Platforms are 42 px apart vertically, so each one is reachable with a single ground jump (48 px),
  and a fighter (29 px tall) standing under a thin platform fits fully below its drawing (the walk
  line + 3 px of top face + 6 px front face), with 4 px to spare.
- The main platform floats: below and beside it is empty space.
- The blast zone leaves room off every side for recovering and for launches at high %.
- The camera bounds (`Stage.camera_bounds`) are the blast zone with the top cut much lower, as in
  Smash: the view reaches about a double jump above the top platform. A fighter higher than that
  goes off the top of the screen (it isn't KO'd until it leaves the blast zone).

### Stage scene

```
Battlefield            (Node2D, stage/stage.gd)
├── BackgroundLayer    (CanvasLayer, layer −1)
│   └── Background     (Sprite2D + haze shader, slight parallax)
├── Light              (CanvasModulate: the stage's light color)
├── PlatformLook       (Node2D, stage/platform_look.gd, z_index −1: the platforms behind the fighters)
├── PlatformFront      (Node2D, the same script with `front` on, z_index 1: the thin platforms' fronts)
├── MainPlatform       (StaticBody2D, layer stage_solid) + CollisionShape2D (ConvexPolygonShape2D: flat top, sloped underside)
├── Platforms          (Node2D)
│   ├── Left / Right / Top   (StaticBody2D, layer stage_platform, one-way collision)
├── P1Spawn, P2Spawn   (Marker2D)
```

`stage.gd` exports the blast zone as a `Rect2`, applies a `StageData` (`apply(data)`), provides
the platform rectangles for the snapshot, and the ledges (`get_ledges()`, computed from the main
platform's collision shape: its two top corners; see [fighter](fighter.md#ledge)). Pass-through platforms have a 4 px tall one-way collision
shape at their top edge. `floor_below(point, platforms = false)` returns the y of the nearest floor top at or below
`point` whose x range holds `point.x`, or `INF`: the main platform only (Michael's hand goes
through the pass-through platforms), or with `platforms` also the pass-through platforms
(Fidusen's peels land on them; his books, like Michael's hand, go through them).

### Platform look (perspective)

The platforms are drawn in code, in perspective, as if seen from slightly above and in front.
Collision is unchanged by any of this.

- **Top face:** recedes toward the camera's center x (the vanishing x). A point `d` pixels toward
  the viewer from the walk line is drawn at `vanish_x + (x − vanish_x) × (1 + 0.011 × d)`, so the
  top face matches the collision exactly along the walk line, is wider in front of it and narrower
  behind it. Depth behind / in front of the walk line: main 8 / 6 px, thin platforms 4 / 3 px — the
  fighter stands about in the middle of the top face.
- **Front face:** as wide as the top face's front edge; a stack of bands (trim, bricks, glass,
  panels…) from the style. Main platform 16 px tall, thin platforms 6 px.
- **Side face:** an end is drawn only if it faces the vanishing x (so panning turns the platforms
  slightly); shaded. Shapes that collapse to no area are skipped.
- **Underside:** the main platform has a dark underside narrowing 20 px on each side over 16 px
  downward, the same wedge as its collision (`MAIN_UNDER_INSET`, `MAIN_UNDER_DEPTH`).
- **Shadows:** each thin platform casts a shadow straight down onto the main platform's top face,
  in the same depth band; the top platform's shadow is fainter.
- **In front of the fighters:** a thin platform is split at its walk line. The part behind it (the
  back of the top face and the back of the side face) is drawn behind the fighters; the part in
  front (the front of the top face, the front of the side face and the front face) is drawn over
  them. The side face splits where its top edge crosses the walk line, at the collision's end. A fighter standing on it looks the same,
  and one jumping or dropping through it passes behind its front face. The main platform is drawn
  wholly behind the fighters (they can't pass through it).

`PlatformStyle` resources (`stage/styles/`) hold the colors and front-face bands:

| Style | Top face | Front face (main, top to bottom) | Extras |
|---|---|---|---|
| school brick | grey `#8a8f99` | white trim 2, orange-red brick 12, dark band 2 | — |
| modern | light concrete `#b9bcc0` | aluminum 2, blue glass with frames 8, dark line 1, concrete panels 5 | glint in every third pane |
| castle | green copper `#4f8f78` | sandstone 2, red brick 4, sandstone 2, red brick 8 | sandstone corner blocks |
| white plaster | dark slate `#5a6270` | slate trim 2, white plaster `#ecebe6` with faint joints 11, grey stone base 3 (thin: 1, 4, 1) | — |
| yellow plaster | warm paving `#c7b09a` | white trim 2, sunny yellow plaster `#fec62c` with faint joints 9, grey stone panels 5 (thin: 1, 4, 1) | — |

### Background

- One image per stage, **528×297** (the 480×270 screen plus 10% to drift), in
  `assets/stage/backgrounds/`.
- Drawn on a `CanvasLayer` behind the world, so zoom doesn't shrink it; it drifts 6% of the
  camera's movement for a sense of distance.
- A shader tones it down so the stage reads in front: colors at 70% saturation, then mixed 35% toward
  the stage's haze color.

## Camera

A smash-style `Camera2D` (`match/match_camera.gd`). Presentation only: it reads fighter positions
and never changes gameplay.

- Every frame it frames a box around every fighter's center (not `KO`) plus a fixed stage focus
  point (240, 160), grown by 120 px on the sides and 80 px above and below. Each fighter's center
  is first moved inside the stage's camera bounds, and the grown box is cut to them, so a fighter
  beyond the bounds (high above the stage) neither drags the view nor zooms it out further.
- Zoom fits that box in the 480×270 view, clamped between 0.77 (zoomed out) and 1.4 (zoomed in),
  and never so far out that the view is bigger than the camera bounds.
- Position and zoom glide toward the target (`1 − e^(−4·delta)` per frame); the first frame jumps
  straight there. The view is clamped to stay inside the camera bounds.
- During the countdown it frames P1 and then P2 close up instead (see [Countdown](#countdown)).
- The window is rendered at its real resolution (`canvas_items` stretch), so zooming is smooth.
