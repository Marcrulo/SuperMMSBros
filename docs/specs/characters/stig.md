# Stig

Stig's own moves and drawings. The shared rules are in [moves](../moves.md)
and the [art guide](../art-guide.md).

## Stig — cross

Stig carries a big gold cross (see [art guide](#look)) and uses it as a sword. He
swings it in the **same three moves as Henrik**, with the same poses, frames, damage, knockback and
charge (see [Henrik](henrik.md#henrik--guitar)); everything else except the specials below (down, side and up) is the default
move set, the cross staying on his back. Besides those, he swings the cross in his other tilts and
aerials like Henrik ([weapon normals](../moves.md#weapon-normals): the same hitboxes, boxes of
their own `.tres` files). Only the hitboxes of the three moves above differ, fitted to the drawn cross (held by the foot of the long
beam, never choked up):

| Move | Hitbox center, size | Reach |
|---|---|---|
| Jab | (22, −10), 22×12 | 33 px |
| Side tilt | (29, −16), 24×12 | 41 px |
| Neutral special | (18, −28), 38×26 | 37 px forward, up to 41 px above the feet |

His charge glow is where the raised cross's beams meet, `charge_glow` (−19, −44).

### Down special — cross smash

Stig's down special replaces the ground energy burst: like a wizard driving his staff into the
ground, he grips the upright cross in both hands, lifts it, and pushes its foot straight down onto
the floor in front of him as he drops to one knee; a burst of holy light shoots out along the
ground ahead, launching whoever it hits **nearly straight sideways**.

- **On the ground:** 10 / 6 / 12 (28) frames (the default down special's, so its animation timing
  fits). Hitbox (36, −10), 56×20 — in front of him only (from 8 to 64 px ahead, up to 20 px
  high): from where the cross's foot hits the floor (about 13 px ahead) out along the light.
  Damage 9, base 180, growth 1.4, angle 10°, FACING: a low, nearly horizontal launch away from
  him.
- **In the air:** he drops straight down at 360 px/s like the default dive, but with **no hitbox**
  on the way (`down_special_dive` with no active frames), then smashes on landing (from frame 1).
- **The light:** a picture drawn in front of him from the impact point on the active frames and a
  little after (see [art guide](#look)); presentation only.
- **Sound:** the burst of light is a choir instead of the default `burst` (`sounds` on
  `down_special.tres` → `characters/stig/sounds/choir.wav`; [character sounds](../sound.md#character-sounds)).

Files: `characters/stig/moves/` (`moveset.tres` + `jab.tres`, `side_tilt.tres`,
`neutral_special.tres`, `down_special.tres`, `down_special_dive.tres`).

### Side special — holy fire

Like Zelda's Din's Fire: Stig stands and **prays** (his `pray` strip, the halo glowing behind his
head) and sends an orb of holy light ahead, which he steers and sets off.

- **Cast:** the default side special's start (it turns toward the held side first, with the same
  turn window). `side_special.tres`: 12 / 0 / 0 frames. On frame 12 the ball appears at (18, −28)
  and he goes on praying (phase `holy_fire`) for as long as it flies.
- **The ball:** 10×10, flies forward at 180 px/s through platforms. Holding up or down steers it:
  its vertical speed moves toward ∓150 px/s at 900 px/s² (back to 0 when neither is held). A down
  held to steer is used up: once he's free it doesn't fast-fall him until down is pressed again. It
  **explodes** when K is let go (once it is at least 8 ticks old), after 48 ticks, or as soon as it
  touches another fighter (or a shield). Leaving the blast zone it's gone without exploding.
- **The explosion:** 40×40 round the ball for 8 ticks, each fighter hit at most once. The longer the
  ball flew, the stronger: from 5 % (base 50, growth 0.8) at 0 ticks to 13 % (base 80, growth
  0.9) at 48 ticks, in between in proportion; angle 50°, away from the explosion's middle.
- **Stig** keeps praying while the ball flies, then 18 more ticks from the explosion; then he's
  free. If he's hit (or anything else ends his prayer) before it explodes, the ball fizzles out.
- **One at a time:** side special does nothing while his ball or its explosion is out.
- **In the air** he sinks slowly while praying (falling at most 40 px/s), and can use it once per
  stay in the air (landing, being hit or grabbing a ledge allows it again); after it he falls
  normally (not helpless).

Files: `characters/stig/` `holy_fire_data.gd`, `holy_fire_ability.gd`, `holy_fire.gd` (the ball
and its explosion, a match entity), `moves/side_special.tres` + `moves/holy_fire.tres`.

### Up special — angel form

Stig turns into a "biblically accurate angel" — interlocking rings covered in eyes inside a ring of
flames — and flies freely in any direction for a moment.

- `up_special.tres`: 8 / 0 / 0 frames, ground and air. In the 8 startup frames he transforms,
  hanging still (no gravity, no steering).
- **Flight** (phase `angel_flight`), 60 ticks: no gravity; his velocity moves toward the held
  direction × 240 px/s at 1800 px/s² (up/down + left/right, diagonals the same speed; nothing held
  = slowing to a hover). No hitbox; he can be hit as usual (being hit ends it). Floors and walls
  stop him as usual; he can't grab a ledge while flying.
- **Afterwards:** back to Stig: in the air he keeps his speed and becomes the launched up special
  (gravity, can grab a ledge) and then `HELPLESS` like after the default up special; on the floor
  he's simply free.
- **Cooldown:** up special can't be used again for 240 ticks from the start of the move (so about
  3 s after the flight); the usual once-per-air-stay rule also applies.
- His hurtbox and body stay his normal ones; only the picture is big.

Files: `characters/stig/` `angel_data.gd`, `angel_ability.gd`, `moves/up_special.tres` +
`moves/angel.tres`.

## Look

### Weapon and own drawings

- **Stig's cross:** a solid gold Latin cross, not a sword: a long beam about 39 px and a crossbar
  16 px wide near the top (the arm above it shorter than the side arms, so it reads as a Latin
  cross even when only the top shows), both beams about 4 px thick with square ends, bevelled (lit
  edges up and right, shaded down and left). He holds it 6 px up from the foot of the long beam
  and swings it like a sword (Henrik's poses, no choking up), so the crossbar is out at the far
  end. It never points below level, so in the follow-throughs it's held out forward instead of
  down into the floor. Frames 112×80 like Henrik's. On his back it hangs diagonally like Gitte's
  scissors, at the same slant: the cross head sticks out behind his neck at head height (left),
  the long beam slants down behind his body, and its foot pokes out just in front of his hip
  (right).
- **Stig's cross smash** (his `down_special`, 5 drawings), like a wizard driving his staff into
  the ground: the cross held upright in front of him in **both hands** (the back fist drawn over
  the beam just above the front one), well clear of his face; lifted higher; then (the strike
  drawing and the next) pushed straight down, its foot on the floor about 13 px ahead, as he drops
  to one knee; then getting up, still holding it upright. **The light** (`burst.png`, 4 drawings
  of 80×28, drawn at ¾ on the floor with its left edge 7 px ahead of his feet, so it starts at the
  cross's foot; 3 ticks each from the first active frame): a white flash where the cross hits,
  with short rays; then warm light fanning out forward along the floor up to ~26° (white core on
  the floor, pale yellow glow and three rays, a gold rim, a dithered far end), with a few
  twinkles; then the same breaking up as it fades. Colors: white (255, 255, 236), pale
  (255, 238, 150), gold (246, 196, 72).

- **The angel** (`angel.png`, made by `tools/sprites/characters/stig.py`, 8 drawings of
  128×128 drawn at ¾ = 96 game px, twice his height): four wide bands (white paper outside with a
  dark pencil outline, grey hatched shading inside) tilted different ways and interlocking like a
  gyroscope, each covered in open eyes (almond outline, dark iris, white glint) along its middle;
  behind them a pale yellow glow and a ring of red-orange flame tongues. The bands slide round
  their own circles one eye-spacing over the 8 drawings (4 ticks each, looping) and the flames
  flicker. Drawn centered on the middle of his body (0, −24 from his feet) instead of his drawing,
  growing in (with a white flash) over the transformation, and a white puff when he turns back.
- **The holy fire** (drawn by the game): the ball is an orb of light, not a fireball — a white
  core in soft layered pale-gold glow that gently pulses, a slowly turning four-point glint
  through it, a few motes of light circling it and a short trail of fading light dots behind;
  the explosion is a white flash, then a burst of light rays, an expanding ring of light and
  scattered motes, growing to the explosion's size and fading.
  While he prays, the select screen's halo glows behind his head.

## On the character select

The signature move when locked in ([menus](../menus.md#signature-moves)): **Praying:** his own strip `pray` (`fighter_pray.png`, 3 drawings, made by `tools/sprites/characters/stig.py`): 0 bringing his hands together; 1 his hands folded at his chest (both palms pressed together, fingers up, a dark line between the hands), head bowed, eyes shut; 2 the same, breathing (a pixel lower). Shown 0 for 8 ticks, then 1, 2, 1, 2 for 14 each, 1 for 10. While he prays (ticks 9–74) a **halo** glows behind his head (drawn by the game, behind him: `HaloSelectExtra`, `characters/stig/halo_select_extra.gd`): a soft pale-gold glow, radius 11 px round the middle of his head (1, −25 from his feet), brighter toward the middle with a thin bright ring, fading in and out over 10 ticks and gently pulsing. (Later: praying may become one of his moves.)
