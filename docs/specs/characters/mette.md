# Mette

Mette's own moves and drawings. The shared rules are in [moves](../moves.md)
and the [art guide](../art-guide.md).

## Mette — potions

Mette is a chemistry and physics teacher. She throws flasks of potion that leave **puddles** on the
floor, and a flask of another colour thrown onto a puddle sets off a **reaction**. Puddles and
reactions affect **everyone, Mette too**. Her neutral, down, side and up specials are her own; everything else
is the default move set, and her neutral special smashes a flask in front of her. Every number
below is a starting value, tuned in playtesting.

**The potions** (in switching order): 🔴 **red** (acid), 🔵 **blue** (ice), 🟢 **green** (glue). She
holds red at every spawn.

**Down special — pick a potion** (`down_special.tres` with `ability` → `PotionData`): 8 / 0 / 7
(15) frames, on the ground or in the air (no dive). On frame 8 her potion switches to the next
colour: red → blue → green → red. The HUD card shows the colour she holds (see [Look](#look)).
The flask in her hand during the move shows only the new colour, from frame 1.

**Neutral special — flask smash** (`neutral_special.tres`): no charge, 8 / 4 / 14 (26) frames, on
the ground or in the air. She smashes the flask she holds in front of her: hitbox (16, −16),
20×18, launching toward her facing side; what it does depends on her potion (its hit is
`smash_red` / `smash_blue` / `smash_green` in `PotionData`):

| Potion | Effect | Hit |
|---|---|---|
| 🔴 red | **damage** | 15 %, base 110, growth 0.9, angle 40° |
| 🔵 blue | **knockback** | 6 %, base 180, growth 2.2, angle 40° |
| 🟢 green | **stun** | 6 %, base 50, growth 0, angle 40°, then the victim is stunned (dizzy, as after a shield break) for 90 ticks (`smash_stun`) |

- A shield blocks it (no stun). It leaves no puddle. She keeps her potion.
- The stun comes through `Fighter.stun()` ([fighter](../fighter.md#shield)).


**Side special — throw a flask** (`side_special.tres` with `ability` → `PotionData`, the same
resource): 10 / 0 / 14 (24) frames, on the ground or in the air. On frame 10 a flask of the
colour she holds leaves her hand at (12, −18), flying toward her facing side at 230 px/s, 40°
upward, falling with gravity 700 px/s². **Again 40 ticks after a throw** (the
[throw cooldown](../moves.md#side-special--projectile)), even while her flask is still in flight.

- **It shatters** when it lands on a floor (the main platform or a pass-through platform, coming
  down onto its top), when it touches another fighter, or a shield. Its own thrower can't be hit
  by her flask in flight.
- **Hitting a fighter:** 4 % damage, base 80, growth 0.5, angle 40°, launched in its direction.
- **Soaked:** a fighter it hits (not one that shields it) is soaked in the potion (`Soak`,
  `soak.gd`) and feels that colour's puddle effect right away, wherever it is, for 180 ticks
  (`soak_frames`): 🔴 the acid's 2 % every 10 ticks (also in the air), 🔵 the ice's grip and 🟢
  the glue's speed and jump on the floor (as standing in the puddle). One soak per fighter: a new
  one replaces it; a KO washes it off. Drops of the potion run down its body while it lasts.
- **Splash:** where it shatters, its potion falls onto the floor below (the floor it landed on, or
  the floor under where it hit a fighter or shield, if that is at most 48 px below). With no floor
  that close, it splashes away and nothing happens.
- Out of the blast zone or after 120 ticks it is gone (no splash).

**Up special — flask jump** (the default `up_special.tres` frames; the numbers are on
`PotionData`, group *Up special*): 4 frames of startup on the ground or in the air, her flask
still in her hand. On frame 5 she throws it down at her feet, and what lifts her depends on her
potion (each is its own phase: `mette_blast`, `mette_bounce`, `mette_float`):

| Potion | What happens | Lift |
|---|---|---|
| 🔴 red | **blast**: the flask detonates below her feet; the blast stays where it went off | vertical speed −430 px/s, then gravity; steering up to 60 px/s |
| 🟢 green | **bounce**: a green rubber ball appears below her feet and bounces her up | −400 px/s, then gravity; steering up to 80 px/s |
| 🔵 blue | **float**: steam and bubbles carry her up slowly | a steady −70 px/s for 90 ticks; steering up to 110 px/s |

- Her horizontal speed on frame 5 is `move_x ×` her potion's steering speed.
- 🔴 **The blast** (`up_blast.tres`): its area is 44 × 28, its bottom center 10 px below her feet
  where she was on frame 5, for the blast's first 6 ticks: 11 %, base 150, growth 1.2, angle 80°,
  away from her. It never hits her.
- 🟢 **The ball** (`RubberBall`, `rubber_ball.gd`): a circle of radius 14, centered 8 px below her
  feet where she was on frame 5. It lasts 24 ticks and doesn't move. Another fighter that touches
  it is pushed once (`up_ball.tres`: 3 %, base 190, growth 0.9), launched **in the direction from
  the ball's center to its center** (that direction's angle, not the hit's `angle_deg`). It
  never pushes her.
- When the blast's or bounce's rise stops (or the float's 90 ticks are up), she is `HELPLESS`, as
  after the default up special: once per stay in the air, and landing ends it.
- She keeps her potion; it leaves no puddle. Her hand is empty from frame 5 to the move's end.
- Sounds: the blast the default `burst`, the bounce the default `boost`, the float her blue
  splash.

**Puddles:** a splash on the floor makes a puddle of its colour: 56 px wide, its bottom center on
the floor at the splash point; its area is 56 × 6 above the floor. It lasts 720 ticks (12 s). **Up
to 4 puddles** of hers at once: a 5th removes her oldest (no reaction).

- A splash that lands on a puddle (its point within the puddle's width, on the same floor):
  - **same colour:** the puddle is refilled (its 720 ticks start over); no new puddle.
  - **another colour:** a **reaction** at the puddle's center; the puddle is gone.
- A fighter **stands in** a puddle when it is on the floor (not hanging from a ledge, climbing,
  KO'd or held) and its hurtbox touches the puddle's area. Standing in a puddle:
  - 🔴 **acid:** 2 % damage every 10 ticks it stands in it (12 % a second), only while it can be
    hit. No hitstun.
  - 🔵 **ice:** slippery: its ground acceleration and friction are ×0.03, so it slides far.
  - 🟢 **glue:** sticky: its run speed is ×0.2 and its jump speed ×0.45.
- The effects come through the fighter's **ground modifiers** (`Fighter.ground_grip`,
  `ground_speed`, `ground_jump`, see [fighter](../fighter.md#ground-modifiers)), set by the
  puddle for the fighter's next tick.

**Reactions** (each at the puddle's center on the floor; they hit every fighter, Mette too, each
fighter at most once per reaction; a shield blocks them like any hit):

| Colours | Reaction | Area (bottom center on the floor) | Lasts | Hit |
|---|---|---|---|---|
| 🔴 + 🔵 | **steam**: a column that blows fighters upward | 40 × 160 | 50 ticks | 9 %, base 380, growth 1.0, angle 90° |
| 🔴 + 🟢 | **explosion** | 104 × 76 | 6 ticks | 24 %, base 280, growth 2.5, angle 50°, away from its center |
| 🔵 + 🟢 | **elephant toothpaste**: a foam pillar | 40 wide, rising to 72 high | see below | none |

- **The foam pillar** rises out of the floor over 12 ticks, stands for 420 ticks (7 s), then
  shrinks back into the floor over 20 ticks and is gone. Once fully risen, its top is a
  **pass-through platform** (stand on it, jump up through it, drop down through it). While it
  rises, a fighter standing in it is popped up once (vertical speed −560 px/s, no damage, no
  hitstun), so it ends up above the pillar.

Files: `characters/mette/` (`potion_data.gd`, `potion_ability.gd`, `flask.gd`, `puddle.gd`,
`reaction.gd`, `soak.gd`, `rubber_ball.gd`, `potion_badge.gd`, `potion_look.gd`), `characters/mette/moves/` (`moveset.tres`,
`neutral_special.tres`, `smash_red.tres`, `smash_blue.tres`, `smash_green.tres`, `down_special.tres`, `side_special.tres`, `potions.tres`, `steam_hit.tres`, `explosion_hit.tres`, `up_blast.tres`, `up_ball.tres`).

### Sounds

Her own sounds ([character sounds](../sound.md#character-sounds)), in `characters/mette/sounds/`,
set on `PotionData` (`potions.tres`, group *Sounds*) and played through `Match.owner_sound`:

- **Flask smash:** glass breaking when it hits out (`glass.wav`, also `active_sound` on
  `neutral_special.tres`).
- **Thrown flask:** a whoosh when it leaves her hand (`throw.wav`); glass breaking when it shatters
  (`glass.wav`); and, when its potion splashes onto the floor, the colour's splash: blue a watery
  splash (`splash_blue.wav`), green a sticky squelch (`splash_green.wav`), red acid bubbling
  (`splash_red.wav`, cut to 1.2 s). No splash sound when it splashes away (no floor close enough).

## Look

Drawn by the game itself (pixel style, outlined), not by the sprite generator, for now; her body
uses the default poses.

- **Potion colours:** red (220, 52, 52), blue (60, 130, 230), green (90, 190, 70), each with a
  darker and a lighter shade.
- **The flask:** a round-bottomed glass flask (a 7 px bulb and a 2 px neck with a cork), the
  potion filling the bulb; it spins while flying. She **always holds a flask of the colour she
  holds** in her front hand, in every drawing, so it's easy to see which potion is active
  (during the down special, only the new colour, from frame 1). Her hand is empty only from the
  throw to the end of her side special, and from the smash to the end of her neutral special.
  Where her front hand is in each drawing comes from `assets/fighters/slot_10/hands.json`
  (written by the sprite generator: per animation, per drawing, the front fist in game px from
  the feet, facing right); the flask sits upright with its bulb in her fist. The smash
  shows a burst of glass and droplets of her potion's colour in front of her. Her neutral special
  uses the default punch drawings, timed to its frames (wind-up, smash on the active frames, then
  recovery).
- **Puddles:** a flat blob of its colour on the floor, a light rim on top; acid bubbles, ice has a
  white glint, glue has a few drips at its edges.
- **Steam:** grey-white puffs rising up the column, fading out. **Explosion:** an orange-yellow
  ball that grows and fades. **Foam:** a white pillar with a pale blue-green tint, bubbly edges.
- **Flask jump:** her body uses the default up special drawings. 🔴 The blast is an
  orange-yellow ball (as the explosion's) that grows and fades where it went off. 🟢 The ball is a
  shiny green rubber ball (her green's shades, an outline and a light highlight) that squashes
  flat as it bounces her, rounds out, then shrinks away in its last 6 ticks. 🔵 Under her while
  she floats, grey-white steam puffs and small blue bubbles drift down and fade.
- **HUD badge:** on the portrait's bottom-right corner, a small dark square with a flask of the
  colour she holds.

## On the character select

The signature move when locked in ([menus](../menus.md#signature-moves)): **The flask smash** (her `neutral_special` strip: 8 ticks winding up, the smash 4, 7 + 7, the last held 20 more). She holds a red potion's flask (`FlaskSelectExtra`, `characters/mette/flask_select_extra.gd`, drawn with `PotionLook`) while idling on the panel and until the smash, which shows the glass-and-potion burst in front of her; a new flask is in her hand once the move is over.
