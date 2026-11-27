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
  glow is drawn, relative to the feet, facing right; default the fists at (7, −14)), and the
  select screen's info about it, each 1–3: `difficulty` (1 easy to pick up, 3 hard),
  `mobility` (how well it moves around: ground speed, jumps, recovery) and `power` (how hard it
  hits). Set by hand per character, not worked out from its stats. Its sprites are in `assets/fighters/<id>/` (see [art guide](art-guide.md#export)).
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

A fighting-game select screen: big **player panels** with each player's character across the top
half, a fiery background behind a chain-link fence, and two rows of slanted **character cards**
below. You pick a character (it locks in), then confirm with **Ready** to move on.

Screen layout (480×270):

- **Background** (`ui/select_background.gdshader`, worked out per game pixel): a red-orange fire
  glow, slowly turning rays, a chain-link fence, drifting embers and a vignette, in the Sweetie-16
  colors (plum `#5d275d`, red `#b13e53`, orange `#ef7d57`, gold `#ffcd75`). A dark **title band**
  runs across the top (to y 27, with a hot line along its bottom), and the screen darkens below
  y 178 behind the cards.
- **Title** "CHOOSE YOUR FIGHTER", centered, gold `#ffcd75` with a 6 px `#b13e53` outline and a
  shadow: in the **Ink Yugo** brush font at 24 px (top at y 0) when `assets/fonts/ink_yugo.otf` is
  present; otherwise the pixel font.
- **Cut-out portraits:** the portraits' dark background is removed ahead of time by
  `tools/portrait_cutouts.py` (flood fill + OpenCV GrabCut + the dark outline, the biggest piece
  kept, holes filled; a hand hint per portrait where both fail), into
  `assets/fighters/portraits/cutouts/slot_NN.png` (imported with mipmaps). A portrait without a
  cut-out file gets one made by the game's own flood fill when the screen opens.
- **Cards** (`SlantedTile`): 54×40 parallelograms leaning right (top edge 8 px right of the
  bottom), 56 px apart, in two rows, each centered: 8 cards at y 184, 7 at y 227 (half a card in).
  - A card has an orange-to-plum gradient and a dark edge, dimmed while not highlighted.
  - A character with a **portrait** shows its cut-out across the card's width, from 50 portrait px
    down (the face centered), cropped to the card's shape, linear filtering with mipmaps.
  - An **unlocked** character without a portrait shows its own fighter head (the cut used by the
    player cards), nearest-neighbor.
  - A **locked** slot without a portrait is an empty card (blue-grey) with a big gold "?".
    Any locked slot can be highlighted but not chosen.
  - The **last slot**, while it's empty, is **Random** (`Roster.random_slot()`): the usual
    orange-to-plum card with a big gold "?", and it can be chosen (see *Random* below).
  - The highlighted card glows, gets a white border and an inner line in the P1 color `#b13e53`,
    and a small slanted "P1" badge sits on its top-left corner.
  - **Arrows:** left and right wrap within a row; up and down both go to the nearest card in the
    other row (a tie goes to the left one).
  - **Silhouette portraits (off for now):** with `CharacterSelect.SILHOUETTE_PORTRAITS` on, every
    portrait card shows the person as a flat `#29366f` silhouette instead (for when characters are
    unlocked over time), made from the cut-out.
- No hint text on either select screen.
- **Player panels:** P1's on the left (x 0…240), P2's on the right (x 240…480), y 28…180, P2's
  mirrored. Each has:
  - a slanted **stripe** in the player's color (P1 `#b13e53`, P2 `#3b5dc9`) behind the portrait,
    fading down, and a soft glow on the floor under the fighter;
  - the character's big **cut-out portrait** (scale 0.54, top-left corner at (4, −1), mirrored for P2) at the panel's outer side, with a glowing
    **rim** in the player's color (`ui/splash_art.gdshader`), its bottom and lower sides fading
    out; it **slides in** from the outer edge (9 ticks) when the character changes;
  - the **fighter**, drawn from its sprite strips at 2 game px per sprite pixel, nearest-neighbor,
    feet at (176, 146) (mirrored for P2), facing the middle; it plays its **idle** loop;
  - the **name** (`display_name`, shown in capitals) in the brush font, gold with a dark outline,
    30 px, tilted, above the portrait (centered at (98, 27), mirrored for P2); a name wider than
    150 px gets the biggest smaller size that fits (down to 12);
  - an **info plate** over the portrait's shoulders (its bottom-left corner at (2, 150), on the
    outer side; mirrored for P2), not tilted: a dark slanted plate with a line in the player's color along its bottom and two
    lines, the headings in gold in the brush fonts (as `BrushText`, so signs like ":" fall back
    to Permanent Marker): "DIFFICULTY:" followed by three stars (gold for each point, dim for the
    rest), and below it "MOBILITY" and "POWER" side by side, each followed by three slanted pips
    (white for each point, dim for the rest);
    hidden for an empty slot and a silhouette;
  - a slanted **tag** in the player's color: "P1" on P1's panel; P2's "CPU" badge appears when P2
    is revealed.
  - **P1's panel** shows the highlighted character as the highlight moves (an empty slot: nothing,
    named "Coming soon"; Random: the default character's silhouette with a big "?", named
    "Random").
  - **P2's panel** shows a flat silhouette of the default character idling and a big "?" for a
    portrait, unnamed, until P2 is revealed.
- **VS** in the middle between the panels (centered at (240, 92)), big and tilted, in Permanent
  Marker.
- **Ready banner:** a full-width slanted bar (y 190…218) "READY TO FIGHT" on orange with a gold
  edge, sliding in (8 ticks) once P1 has locked in.

### Choosing and locking in

1. The first slot is highlighted when the screen opens (or the last chosen one, when coming back
   from the stage select); nothing is locked in.
2. **Choosing** an unlocked slot (Enter / J / Space, or clicking it) **locks it in**: it sets
   `Game.character_id`, gives P2 a random other character (`Game.pick_p2_character()`), and
   - P1's fighter does its **signature move** (below), then goes back to idle; its panel
     **flashes** (portrait and tag white for 12 ticks);
   - the **announcer** says its name (below);
   - P2's panel reveals P2's character when P1's announcement has finished (its length in ticks,
     plus 10), with the same pose, flash and announcement of its name.
   - the Ready banner appears. The tile highlight stays on the chosen tile.
3. While locked in: **Ready** (Enter / J / Space, or clicking the banner) opens the stage select;
   **Back** (Esc / L) unlocks (P2's panel goes back to the silhouette, the banner hides, the
   announcer stops). The arrow keys do nothing until then. Clicking another tile locks that one in
   instead.
   Choosing a locked slot plays the locked sound and does nothing.

### Random

Choosing the Random card plays the confirm sound and starts a **roulette**: the highlight (and the
"P1" badge and P1's panel with it) **bounces** from one random playable card to another, never the
same card twice in a row, with the move sound on each jump. The jumps start quick and slow down:
`ROLL_JUMPS` (12) jumps, the wait before jump k going from `ROLL_FIRST_WAIT` (3 ticks) to
`ROLL_LAST_WAIT` (16) along a k² curve. It rests on the last card for `ROLL_SETTLE` (24) ticks,
then **locks that character in**, exactly as if it had been chosen (signature move, announcer, P2
revealed, Ready banner). The pick is the menus' own random, like P2's.

- While rolling, Back (Esc / L) stops the roulette (back sound) and the highlight returns to the
  Random card; every other key and the mouse do nothing.
- Back after a random lock-in returns the highlight to the Random card (so Random can be rolled
  again).
- Choosing Random while locked in unlocks (quietly) and rolls.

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

The same fiery background as the character select (glow centered at (240, 115), darker below
y 200).

- **Title** "CHOOSE YOUR STAGE", styled as on the character select (top at y 0).
- **Preview** of the highlighted stage (`StagePreview`): a slanted frame (296×150 at (92, 40), top
  edge 24 px right of the bottom) showing the middle band of the stage's background, with an
  orange glow and a gold border. A newly highlighted stage slides in from the right and fades up
  (8 ticks); choosing one flashes it white (14 ticks).
- **Name** of the highlighted stage (`display_name`), in capitals in the brush font, gold with a
  dark outline, 26 px, slightly tilted, over the top of the preview (centered at (244, 42)),
  shrinking to fit 300 px.
- **Fighters:** P1's and P2's cut-out portraits (with rims in their colors) on each side of the
  preview, with small borderless "P1" / "CPU" badges.
- **Thumbnails:** slanted cards (`SlantedTile`, 64×36) one per stage, in the order `mms`, `fc`,
  `slot_sunset`, `cafe_station`, `lindevej`, `cafe_slotsbio`, 70 px apart, centered (x 33…447),
  top at y 206. The highlighted one glows like a character card.
- **Banner:** choosing a stage slides in a full-width "GET READY" bar (y 104…132, 8 ticks).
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
