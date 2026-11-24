# Menus

The screens before a match: **character select**, then **stage select**, then the match. Pause and
result screens are in [match & stage](match-and-stage.md).

## Flow

```
Character select ──choose──▶ Stage select ──choose──▶ Match
        ▲                          │
        └──────────back────────────┘
```

- The game starts on the character select (`ui/character_select.tscn` is the main scene).
- With `--stage=<id>` on the command line, the menus are skipped and the match starts at once on
  that stage, P1 playing the default character (`slot_01`, Pia) and P2 the second (`slot_02`,
  Gitte), for quick testing; headless runs in M8 use this too. `--char=<name>` (e.g.
  `--char=casper`) sets P1's character instead, with or without `--stage` (see
  [architecture](architecture.md#command-line-options)).
- The choices live in the `Game` autoload (`game/game.gd`, always loaded): `character_id`,
  `p2_character_id` and `stage_id`. The Match reads them when it starts (the `--stage` option wins over `stage_id`).
  `Game` also changes between the screens.

## Controls

Menus use Godot's built-in `ui_*` actions (arrows / d-pad to move, Enter / Space / A to choose,
Esc / B to go back). At startup `Game` also adds the game keys to them, so the same hands work:

| Menu action | Also from |
|---|---|
| `ui_left` / `ui_right` / `ui_up` / `ui_down` | `move_left` / `move_right` / `up` / `down` (A, D, W, S) |
| `ui_accept` | `attack` (J), `jump` (Space) |
| `ui_cancel` | `shield` (L) |

Moving left from the leftmost tile of a row wraps to the rightmost tile of the same row, and right
from the rightmost wraps to the leftmost (on both screens). On the character select, up from the top
row wraps to the bottom row of the same column and down from the bottom row to the top (the stage
select is one row, so it has no up/down).

**The mouse always works:** hovering a tile highlights it (as moving to it does), clicking it
chooses it (as Enter does). The pause menu's choices and buttons work with the mouse too (see
[match & stage](match-and-stage.md#pause)).

## Characters and the roster

- A **`CharacterData`** resource per character (`characters/<name>/character.tres`): `id`,
  `display_name`, `playable`, `portrait` (a select-screen picture, optional) and `stats` (its
  `FighterStats`, which holds its move set; empty for a character that isn't playable yet), and
  optionally `moveset` (its own move set, used instead of the one in `stats`; see
  [moves](moves.md#character-move-sets)) and `charge_glow` (where the neutral special's charge
  glow is drawn, relative to the feet, facing right; default the fists at (7, −14)). Its sprites are in `assets/fighters/<id>/` (see [art guide](art-guide.md#export)).
- The **`Roster`** resource (`fighter/roster.tres`) lists the characters in
  select-screen order and the number of slots: **15**. A slot holding a character that isn't
  `playable`, or past the list, is **locked**.
- v1 has fourteen playable characters in slots 1–14, `slot_01` … `slot_14`, all using
  `default_stats.tres` (the same moves and numbers, for now), each with a portrait
  (`assets/fighters/portraits/slot_NN.png`). Their names: 1 Pia (the default character), 2 Gitte,
  3 Trine, 4 Nina, 5 Michael Bech, 6 Henrik, 7 Stig, 8 Casper, 9 Kim, 10 Mette, 11 Mads,
  12 Sjippepigen (a bronze statue of a girl skipping rope; her portrait is the statue's face with a
  green patina. Two earlier versions are kept unused in `assets/fighters/portraits/`:
  `slot_12_bronze_face.png`, the face in plain bronze, and `slot_12_full_body.png`, the whole
  statue cut out of its gallery photo onto the same navy background), 13 Fidusen
  (a monkey), 14 Magnus (more details later). Slot 15 is empty.
- **Portraits are all 221×279** (RGB), used as they are, with art pixels about 3.13 px wide. A
  new portrait whose art is finer is rebuilt to match: its source image is cut into a 71×89 grid
  of blocks, each block becomes one color, and the grid is scaled back up to 221×279 with hard
  edges (Michael Bech, Mads, Sjippepigen and Fidusen were made this way). Art that is coarser instead
  (Magnus: about 57 art pixels across) can't gain detail, so it is rebuilt on its own grid, lined
  up with its art pixels (57×72 blocks, about 3.9 px each), rather than forced onto 71×89. A block's color is not the average
  (that blurs): the block's pixels are split into two color groups (k-centroid, k = 2) and it
  takes the larger group's color, except that a dark group (brightness under 70/255) covering at
  least 30% of the block, and clearly darker than the other, wins, so thin outlines stay
  unbroken. They're drawn in a pixel-art style that is
  finer than the game's pixels (around 3 px per art pixel, with eyes in even finer detail), so they
  aren't converted to the game's pixel grid: every conversion tried (k-centroid shrinking, snapping
  to their 3.13 px art grid) deformed the eyes. Instead the select screen shows them near their
  native size (below).
- Only P1 chooses. When P1 chooses, P2 (the dummy, later the CPU) gets a random other playable
  character, so the two never play the same one. (The menus' own random pick, not the Match's
  seeded RNG: it happens before the match.)

## Character select

Two players' worth of room: the grid of tiles in the middle, a **player panel** on each side with
that player's fighter, big and animated. You pick a character (it locks in), then confirm with
**Ready** to move on.

Screen layout (480×270, background `#1a1c2c`):

- **Title** "CHOOSE YOUR FIGHTER", centered, `#f4f4f4`: in the **Ink Yugo** brush font at 24 px
  (top at y 4) when `assets/fonts/ink_yugo.otf` is present; otherwise the pixel font at 16 px (top
  at y 14).
- **Grid:** 5 columns × 3 rows of 44×44 tiles, 4 px apart, centered (x 122…358), top at y 40
  (bottom at y 180). A tile's picture fills its inside, 40×40 (2 px border).
  - A character with a **portrait** shows its face: the square (0, 6), 221×221 (a square as wide
    as the portrait, starting 6/221 of its width from the top), drawn into the picture with
    linear filtering and mipmaps (the portraits are imported with mipmaps).
  - **Silhouette portraits (off for now):** with `CharacterSelect.SILHOUETTE_PORTRAITS` on, every
    portrait tile, locked or not, shows the face as a silhouette instead (for when characters are
    unlocked over time). The silhouette is made from the face square when the screen opens (once
    per portrait, then remembered): the background is flood-filled in from the square's top, left
    and right edges (pixels within 40/255 RGB distance of the background color, the average of
    its top-left 8×8 corner), cleaned up with a 3×3 majority pass so stray specks and thin leaks
    disappear, and becomes transparent; everything else, the person, becomes flat `#29366f`. It's
    drawn the same way as the face, with its own mipmaps.
  - An **unlocked** character without a portrait shows its own fighter head (the cut used by the
    player cards, 20×20) stretched to the picture, nearest-neighbor, on a `#333c57` square.
  - A **locked** slot without a portrait shows the default character's head as a flat silhouette
    in `#29366f`.
    Any locked slot can be highlighted but not chosen.
  - The highlighted tile has a 2 px border in the P1 color `#b13e53` and a small "P1" badge on its
    top-left corner (`#f4f4f4` pixel-font text on the P1 color).
- No hint text on either select screen (no "move with…/choose with…" line).
- **Player panels:** P1's on the left (x 6…116), P2's on the right (x 364…474), y 40…200, a
  `#333c57` square with a 2 px border in the player's color (P1 `#b13e53`, P2 `#3b5dc9`).
  - At the top a **tag** in the player's color: "P1", and "CPU" for P2.
  - The **fighter**, drawn from its sprite strips, big: 2 game px per sprite pixel (a 64 px frame
    is 128 px tall; in the default 1440×810 window every sprite pixel is exactly 6 screen pixels,
    so the pixel art stays even), nearest-neighbor, clipped to the panel, feet at the panel's bottom center less 30 px (y 170), facing the
    grid: P1 faces right, P2 left (with its own facing-left strips where it has them, as in the
    match). It plays its **idle** loop.
  - Below the fighter, its **name** (`display_name`), 16 px, centered on the panel; a name too
    wide for the panel (less 3 px each side) gets the biggest smaller size that fits.
  - **P1's panel** shows the highlighted character as the highlight moves (nothing for an empty
    slot, named "Coming soon": no "?", the brush font can't draw it).
  - **P2's panel** shows a flat `#29366f` silhouette of the default character idling, unnamed, until
    P1 locks in.
- **Ready banner:** below the grid (x 122…358, y 186…206), "READY TO FIGHT" on the P1 color,
  shown only once P1 has locked in.

### Choosing and locking in

1. The first slot is highlighted when the screen opens (or the last chosen one, when coming back
   from the stage select); nothing is locked in.
2. **Choosing** an unlocked slot (Enter / J / Space, or clicking it) **locks it in**: it sets
   `Game.character_id`, gives P2 a random other character (`Game.pick_p2_character()`), and
   - P1's fighter does its **signature move** (below), then goes back to idle; its panel
     **flashes** (border and tag in `#f4f4f4` for 12 ticks);
   - the **announcer** says its name (below);
   - P2's panel reveals P2's character when P1's announcement has finished (its length in ticks,
     plus 10), with the same pose, flash and announcement of its name.
   - the Ready banner appears. The tile highlight stays on the chosen tile.
3. While locked in: **Ready** (Enter / J / Space, or clicking the banner) opens the stage select;
   **Back** (Esc / L) unlocks (P2's panel goes back to the silhouette, the banner hides, the
   announcer stops). The arrow keys do nothing until then. Clicking another tile locks that one in
   instead.
   Choosing a locked slot plays the locked sound and does nothing.

Timing on this screen is counted in ticks (60 a second) by the screen's own physics step.

### Signature moves

Locked in, each fighter plays its own **signature move** once, about 1–1.5 s, then idles. It is
the character's `CharacterData.select_pose`, a `SelectPose` (`ui/select_pose.gd`):

- `animation`: the strip to draw (any of the character's strips: a match animation such as
  `down_special` or `run`, or one of its own, such as Pia's `puff`);
- `drawings`: which of the strip's drawings to show, in order (empty: all of them, in order);
  `strip_drawings`: how many drawings the strip has (0: as many as the match animation has);
- `ticks`: how long each of those is shown (empty: the match animation's timing);
- `repeat`: how many times the sequence plays (a loop such as running in place); `hold`: extra
  ticks on the very last drawing;
- `shift_x`: panel px the fighter steps sideways for the move (negative: back, away from the way
  it faces), easing there over the first 6 ticks and back over the last 6 (`SHIFT_TICKS`): room
  for something long in front of it;
- `extra` (optional), a `SelectPoseExtra`: draws what the game draws around the fighter in the
  match (a held prop, ropes, a flame, notes, a halo), on the panel, mirrored with the fighter: `draw()` over the fighter, `draw_behind()` behind it. It is drawn from
  the moment the character shows on the panel, given the ticks since its signature move started
  (0 before it has), so a prop can be held while idling and an effect can stay after the move (it
  isn't drawn on a silhouette). Its numbers are in game px from the feet, scaled like the fighter.

A character without a `select_pose` does the default: its `neutral_special` strip, each drawing
shown twice as long as in the match, the last one held for 30 ticks more. Each character's own
signature move is in its spec (`docs/specs/characters/<name>.md`, "On the character select").

## Stage select

- **Title** "CHOOSE YOUR STAGE", centered, `#f4f4f4`: in Ink Yugo at 24 px (top at y 2) when the
  font is present; otherwise the pixel font at 16 px (top at y 10).
- **Preview** of the highlighted stage: its background at 240×135 (scaled down), centered, top at
  y 32, with a 1 px `#f4f4f4` border.
- **Name** of the highlighted stage (`display_name`), 8 px, centered, top at y 174.
- **Thumbnails:** one per stage, in the order `mms`, `fc`, `slot_sunset`, `cafe_station`,
  `lindevej`, `cafe_slotsbio`, each 64×36, 8 px apart, centered (x 28…452), top at y 190. The highlighted one has a 2 px `#b13e53` border.
- The first stage is highlighted when the screen opens (or the last chosen one). Choosing sets
  `Game.stage_id`, and the **announcer** says the stage's name at once (below); the screen stays
  until the name has been said (its length in ticks, plus 10), then the match starts. A stage
  without a recording starts at once (after the 10 ticks). While waiting, nothing else does
  anything: the arrows, Back and choosing again are ignored. Back (before choosing) returns to the
  character select.

## Sound

- **Menu music:** `assets/music/menu.ogg` loops on both select screens without restarting between
  them (the `Game` autoload plays it, on the `Music` bus) and stops when the match starts. Not
  committed, like the stage music.
- **Sound effects** (`SFX` bus), played by `Game` so they finish even when the screen changes:

| Sound | When | File | Source |
|---|---|---|---|
| move | the highlight moves to another tile (not when a screen opens) | `assets/sfx/menu_move.wav` | "navigation" by Andy Rhode (rhodesmas.com), CC BY 3.0 — credited in `assets/sfx/CREDITS.txt` |
| confirm | a character or stage is chosen | `assets/sfx/menu_confirm.wav` | the user's `select` sound; license unknown, so **not committed** (in `.gitignore`) |
| back | back from the stage select, or unlocking on the character select | `assets/sfx/menu_back.wav` | synthesized (`tools/gen_menu_sfx.py`): two falling square-wave notes |
| locked | choosing a locked slot | `assets/sfx/menu_locked.wav` | synthesized: a low detuned buzz, about 0.2 s |

- **Announcer:** a voice says a character's name when it is locked in (P1's, then P2's):
  `assets/sfx/announcer/<character id>.wav`, one per character (made by `tools/gen_announcer.py`,
  which cuts the user's one recording of all the names, in roster order, at the pauses between them,
  and loudness-normalizes each like the menu sounds). `Game` plays it (`play_announcer()`), on the
  `SFX` bus, one at a time: a new name stops the one before. A character without a file is
  silent.
- The announcer also says a stage's name when it is chosen: `assets/sfx/announcer/stages/<stage
  id>.wav`, one per stage (`tools/gen_announcer.py --stages`, cut the same way from the user's
  recording of the stage names in thumbnail order). `Game.play_stage_announcer()`, same player.

- A sound whose file is missing is simply silent.
- **Never muted here:** the music and sound-effect mute choices (pause menu) apply only in the
  match. While a select screen is open (`Game.in_menu`), both buses play whatever the choices are; they
  take effect again when the match starts.
