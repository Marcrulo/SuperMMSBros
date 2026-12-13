# Fidusen

Fidusen's own moves and drawings. The shared rules are in [moves](../moves.md)
and the [art guide](../art-guide.md).

## Fidusen — banana, book, vine

All four of Fidusen's specials are his own; his normal attacks are the default move set.

### Movement — light and quick

He's a lightweight: clearly faster on the ground and in the air, and he flies further when hit.
He is **not** floatier: gravity, fall speed and jumps are the default's. His own stats
(`characters/fidusen/stats.tres`, a copy of the defaults) differ in:

| Stat | Fidusen | Default | Effect |
|---|---|---|---|
| `weight` | 0.85 | 1 | launched about a sixth faster/further (and stunned longer) |
| `run_speed` | 130 | 100 | |
| `dash_speed` | 220 | 170 | |
| `sprint_speed` | 195 | 150 | |
| `ground_accel` | 1800 | 1200 | reaches top speed sooner |
| `air_speed` | 120 | 90 | |
| `air_accel` | 600 | 400 | snappier air steering |

**Down special — banana peel** (`down_special.tres` with `ability` → `PeelData`):

- 8 / 0 / 10 (18) frames, on the ground or in the air (no dive). On frame 8 a peel appears at
  (8, 0) from his feet, facing side mirrored. In the air it falls at 300 px/s to the floor below it
  (the main platform or a pass-through platform: `Stage.floor_below(point, true)`); with none, it
  falls out of the blast zone and is gone.
- **Up to 3 peels** of his at a time: a 4th removes his oldest. Each lasts 600 ticks (10 s).
- **Tripping:** a fighter other than Fidusen who is on the ground (a grounded state, not `LEDGE`,
  `LEDGE_CLIMB`, `KO` or `TRIPPED`), can be hit, and whose hurtbox touches a landed peel (12×4,
  bottom center at the peel's position) slips: 3 % damage, no launch (horizontal speed 0), state
  `TRIPPED` for 45 ticks, and the peel is gone. Shields don't protect from it. A peel trips one
  fighter. Jumping over it is safe (airborne fighters don't trip).

**Neutral special — book** (`neutral_special.tres` with `ability` → `BookData`; phase
`book_throw`, entity `Book`): no charge, on the ground or in the air (normal air movement).
10 / 0 / 12 (22) frames; on frame 10 the book leaves his hand at (14, −16), thrown at 25° upward
(`BookData.angle_deg`) at 240 px/s (`projectile_speed`), falling with gravity 700 px/s²
(`BookData.gravity`), spinning. Hitbox 10×8; damage 7, base 120, growth 0.7, angle 40°,
launched in its flying direction. It's gone on a hit or a shield, when it lands on the main
platform (it passes through the pass-through platforms), out of the blast zone, after 120 ticks
(`projectile_lifetime`), or when he's KO'd. **Again 40 ticks after a throw** (the
[throw cooldown](../moves.md#side-special--projectile)), even while his book is still out.

**Side special — pounce** (`side_special.tres` with `ability` → `PounceData`; phases `pounce`,
`pounce_cling`), like a monkey flip: he leaps at the opponent, latches on and hits them.

- Turns toward the held side first (as any side special). On the ground or in the air, but
  **once per stay in the air** (used again after landing, or after being hit). No projectile.
- **Crouch:** frames 1–8 (`startup`) he stops dead (no gravity).
- **Leap:** on frame 8 he jumps forward at 185 px/s up (`leap_up`) with his own gravity
  900 px/s² (`leap_gravity`), no steering. Horizontal speed: if an opponent who can be hit is ahead
  of him (center within 110 px ahead, `aim_range`, and 80 px above or below), just enough to reach
  their center x at the top of the arc (≈ 12 ticks), between 100 and 240 px/s (`min_speed`,
  `max_speed`); with no one, 210 px/s (`leap_speed`): a leap from the ground ≈ 85 px long and
  19 px high.
- **Catch:** while leaping (frames 9 … 8 + 28, `leap_frames`: a whole leap from the ground lasts ≈ 25 ticks; not after landing) his grab box
  (center (10, −16), 20×24) catches the first other fighter it touches who can be hit — through a
  shield (a grab). → `pounce_cling`.
- **Miss:** landing during the leap: he stops and stays crouched 24 ticks (`landing_frames`: a miss is punishable),
  then is free. Still in the air after `leap_frames`: the move ends and he falls freely (not
  helpless).
- **Cling** (`pounce_cling`, 24 frames, `cling_frames`): the caught fighter is held (`HELD`, as
  by a grab) where they are; Fidusen hangs on their near side, his feet at (−8 × facing, −10)
  from theirs. Neither can be hit. On cling frame 10 (`strike_frame`) he hits them
  (`strike_hit`: damage 11, base 230, growth 1.9, angle 40°: it can KO, launched the way he faces) and kicks
  off backward at (−110 × facing, −200) px/s, then moves like any airborne move (steering,
  gravity) until the 24 frames are over.

**Up special — vine** (`up_special.tres` with `ability` → `VineData`):

- 6 frames of startup (no launch), on the ground or in the air; once per stay in the air like the
  default up special.
- On frame 6 the Match picks: the nearest **ledge** that nobody holds, whose corner is at most
  150 px from his center (`ledge_range`), that he's beside or below (feet at most 4 px above the corner, not more
  than 4 px on the stage side of it), and that the vine reaches **upward**: the line from his
  hands (`VINE_HANDS`, 2 px forward and 36 px above his feet) to the corner rises at least 10°
  above horizontal (`min_aim_degrees`; never level, never downward) → **pull**: over 12 ticks he moves in a straight line to the
  ledge's hang position (no physics), then grabs it (as a normal ledge grab).
- Otherwise → **swing**: a vine hangs from an anchor 170 px (`length`) straight above his feet. He swings
  **toward the middle of the stage** (the x halfway between its two ledges), whichever way he was
  facing: he turns to face that way first (exactly at the middle he keeps his facing). He swings
  at a constant 2.09 rad/s: 60° in 30 ticks, his feet at `anchor + 170 × (sin φ × facing, cos φ)`
  (moved with physics, so floors and walls stop him). Then he lets go with the swing's speed
  (170 × 2.09 px/s along the arc's tangent: about (176 × facing, −308) px/s) and carries on like a launched up special: air steering, gravity,
  `HELPLESS` once he stops rising, ledges can be grabbed while rising.
- Getting hit ends the vine.

Files: `characters/fidusen/moves/` (`moveset.tres`, `down_special.tres`, `peel.tres`,
`side_special.tres`, `pounce.tres`, `pounce_strike.tres`, `neutral_special.tres`, `book.tres`,
`up_special.tres`, `vine.tres`).

## Look

### Fidusen's peel and book

Drawn by the 64 px generator in the same style (outline, three tones), at ¾ in the game:

- `assets/fighters/slot_13/peel.png`: a banana peel lying on the floor, 16×8, one drawing:
  yellow with brown tips, three floppy flaps; its bottom center is the peel's position.
- `assets/fighters/slot_13/projectile.png`: a book, 3 drawings of 16×16 turned 120° further each
  (it spins): a red cover with white page edges.
- His own **down special** pose (5 drawings: bend, drop, crouch, rise, stand) and **side special**
  strip `fighter_side_special.png`, used by the **book throw** (B, `book_throw` plays it with
  the side special's timing; 4 drawings: wind back, throw over the shoulder, follow-through, stand).
- `assets/fighters/slot_13/fighter_pounce.png`: the pounce, 5 drawings: 0 crouched to spring
  (the crouch and the landing after a miss); 1 leaping, stretched out flat, arms reaching
  forward, legs trailing; 2 clinging (knees up, both arms gripping in front); 3 the strike (front
  fist driven down and forward), shown for 6 ticks from `strike_frame`; 4 kicking off backward,
  tucked.

## On the character select

The signature move when locked in ([menus](../menus.md#signature-moves)): **Eats a banana:** his own strip `eat` (`fighter_eat.png`, 4 drawings, made by `tools/sprites/characters/fidusen.py`): 0 a peeled banana in his front fist at his chest (the pale fruit standing up, the three yellow flaps hanging over his fist, the brown stub under it); 1 a bite (the banana at his mouth, eyes shut); 2 chewing (the banana shorter, bobbing); 3 the empty peel held out. Shown 0 10 ticks, 1 10, 2 12, 1 10, 2 12, 3 20.
