# Michael Bech

Michael Bech's own moves and drawings. The shared rules are in [moves](../moves.md)
and the [art guide](../art-guide.md).

## Michael Bech — football

Michael's side special kicks a football (soccer ball) instead of the default projectile. It
works like the [side special](../moves.md#side-special--projectile) (same frames 10 / 0 / 12, one projectile
at a time, passes through platforms and floors, disappears on a hit, a shield, the blast zone or
after 120 ticks), with these differences:

- **It flies at an angle**, in a straight line, toward his facing side: angle 0 is straight ahead,
  positive is upward, between −45° and 45° (`MoveData.aim_cone_deg` = 45).
- **Aimed at the nearest enemy he can see:** on the tick the ball appears, every other fighter
  that isn't KO'd and whose center is on his facing side, within the ±45° cone from the ball and
  at most 200 px from it (`MoveData.aim_range`) counts; the ball flies straight at the nearest
  one's center.
- **Otherwise a random angle** between −45° and 45°, from the Match's seeded RNG.
- It appears at (14, −8) from his feet (at his kicking foot), 240 px/s, hitbox 8×8. Damage 6,
  base 110, growth 0.6, angle 30°, launched in the ball's direction (left or right).
- It spins while flying (its own picture: [art guide](#michaels-football)).
- File: `characters/michael/moves/side_special.tres`.

A projectile's flight angle is 0 for every other side special (straight ahead, as before).

## Michael Bech — big hand

Michael's neutral special summons a giant white-gloved hand that
hovers in front of him a moment, then slams down. Everything else is the default move set.

- **Summon** (`neutral_special`, no charge): 6 / 0 / 6 (12) frames, on the ground or in the air.
  On frame 6 the hand appears. Then Michael is free again (6 frames of recovery); the hand
  carries on by itself.
- **Two hands at a time:** while 2 of his hands are out, the K press does nothing (`max_hands`).
- **Where:** the hand's palm (the bottom center of its hitbox) appears at (60, −50) from his feet,
  facing side mirrored, and stays at that spot however Michael moves.
- **Hover:** 24 ticks (0.4 seconds) in place. Touching it hurts a little: hitbox 28×20 above the
  palm, damage 4, base 100, growth 0.4, angle 45°, AWAY (from the hand's center). It hits each
  fighter at most once while hovering.
- **Slam:** then it drops straight down at 960 px/s, through the pass-through platforms, until
  its palm reaches the main platform (`Stage.floor_below()`), and stays there 8 ticks (the
  impact). While dropping and during the
  impact: damage 14, base 280, growth 1.5, angle 90° (straight up), AWAY. It hits each fighter
  at most once during the slam (a fighter hit by the hover can be hit again by the slam).
- With no main platform under it, it keeps falling and disappears when it leaves the blast zone.
- It disappears after the impact, when Michael is KO'd, or on `Match.reset()`. A shield blocks it
  like a projectile hit (the hand keeps going). It can't hit Michael.
- **Data:** the summon is a `MoveData` whose `ability` is a `HandData` resource (offset, size,
  hover frames, slam speed, impact frames, `max_hands`, `hover_hit` and `slam_hit` as `MoveData` for the hit
  values). Files: `characters/michael/moves/` (`moveset.tres`, `neutral_special.tres`,
  `hand.tres`, `hand_hover_hit.tres`, `hand_slam_hit.tres`).

## Michael Bech — camera flash

Michael's down special bends him forward with his phone held down low, just in front of his
feet, its camera pointing up, and fires the flash upward and a little forward. Whoever the flash catches takes a small hit
and is dazed for a second. It replaces the default down special (no dive, no burst).

- **Phase** `camera_flash`: 12 / 4 / 20 (36) frames, on the ground or in the air. On the ground he
  slides to a stop; in the air he keeps falling and steering (the default movement during a
  special). Usable again as soon as it ends (no once-per-air limit: it gives no lift).
- **The flash** (the hitbox, frames 13–16): a column rising from the phone in front of him,
  (26, −30), 44×56 (from just past his front edge to well in front of the phone, from the floor
  to high above his head: it leans forward). The light cone is drawn to the hitbox's top corners,
  so it leans forward too. Damage 4, base 60,
  growth 0.2, angle 80°, AWAY: a small pop upward. It hits each fighter at most once per flash.
- **Dazed:** a fighter the flash hits (not one that shields it) is stunned right after the hit:
  60 ticks of the shared stun (`Fighter.stun()`: dizzy, can't act; any hit ends it).
- **No stun-lock:** a fighter dazed by the flash can't be dazed by it again for 180 ticks from that
  moment (it still takes the hit). Each fighter is timed separately; the timers reset with
  `Match.reset()`.
- **Data:** the move is a `MoveData` (frames, hitbox, hit) whose `ability` is a `FlashData`
  (`stun_frames` 60, `stun_immunity_frames` 180). Files: `characters/michael/moves/`
  (`down_special.tres`, `flash.tres`).

## Michael Bech — little sun

Michael's up special raises both hands above his head, and a small sun appears over his head,
between them, with a heat aura that burns whoever is close. It replaces the jump boost: **no lift**, so he has no recovery move (only
his jumps). Every sun leaves his skin a little more sunburnt.

- **Phase** `sun`: 50 / 0 / 14 (64) frames, no hitbox of the move's own, on the ground or in the
  air. He raises his hands (frames 1–10, `raise_frames`); the sun is out on frames 11–50; he lowers
  them (51–64). On the ground he slides to a stop; in the air he keeps falling and steering
  (the default movement during a special). It never uses up `up_special_available` and gives no
  lift; when it ends in the air he's free to act (not helpless). Usable again as soon as it ends.
- **The heat aura** (frames 11–50): a 60×60 box centered on the sun, at (1, −44) from his feet
  (over the middle of his head, a little above it), mirrored to his facing. Whoever it touches (not Michael) takes a
  small hit: damage 2, base 40, growth 0.1, angle 50°, launched away from the sun (left or right of
  its center; his facing when level with it). The same fighter can be burnt again every 12 ticks
  (`heat_interval`, counted from each hit or block, per fighter): standing in it for the whole
  sun is up to 4 hits (8 %). A shield blocks it (each touch chips the shield). Timers reset at
  every spawn.
- **The flare** (frame 50, the sun's last frame out): the sun flares, and whoever is in the aura
  then takes the launcher instead, whatever their burn timer: damage 5, base 190, growth 2.0,
  angle 60°, away from the sun (`flare_hit`, `sun_flare_hit.tres`, the same 60×60 box). The small
  burns hold a fighter near the sun; the flare sends it off, and KOs at high damage (like the
  last hit of a multi-hit move). Standing in the whole sun: 4 burns + the flare, 13 %. Its look: a
  bright ring bursting from the sun to the aura's edge over 8 ticks, fading.
- **A hit stops it** like any move; the sun goes with it.
- **Sunburn** (presentation only; the count is gameplay state that only the look reads): each sun
  that comes out (frame 11 reached) makes him one step redder, in 3 steps (`burn_steps`): ⅓, ⅔,
  then fully burnt (very red) from the third sun on. At every spawn (a new stock) it goes back to
  none. See
  [the look](#michaels-sun).
- **Data:** the special's `MoveData.ability` is a `SunData` (`sun.tres`: `raise_frames` 10,
  `heat_hit` (`sun_heat_hit.tres`: the aura's box and hit values), `heat_interval` 12,
  `flare_hit` (`sun_flare_hit.tres`), `burn_steps` 3); the `SunAbility`. Files: `characters/michael/moves/`
  (`up_special.tres`, `sun.tres`, `sun_heat_hit.tres`, `sun_flare_hit.tres`).

## Look

### Michael's sun

His own strip, `assets/fighters/slot_05/fighter_sun.png` (4 drawings, made by
`tools/sprites/characters/michael.py`): raising both hands; both held just above his head, elbows
bent a little inward (the back arm reaching up as far as the front one: the shared generator's
`back_reach`); the same with his eyes
squeezed shut against the glare; lowering them, out to the sides. Shown:
drawing 0 for frames 1–5, 1 for 6–10, 2 while the sun is out (11–50), 3 for 51–64.

The game draws the sun itself (presentation only), centered at the aura's center: a yellow disc
(radius 6) with a lighter core and an orange rim, 8 short rays slowly turning, growing from
nothing over the first 6 ticks it's out and shrinking away over the first 6 ticks of the lowering.
Behind him, a faint orange glow (radius 30) round the sun, gently pulsing, shows the heat aura.

**Sunburn:** his skin colors (skin, shade, light, stubble) are shifted toward a burnt red by his
sunburn amount (0 = as drawn, 1 = fully burnt, very red: skin (226, 56, 44), shade (168, 30, 30),
light (244, 96, 80), stubble (196, 44, 38)), by a small shader on his visuals that changes only those
exact colors (`characters/michael/sunburn.gdshader`). Everything else (hair, shirt, outline) stays.

### Michael's football

`assets/fighters/slot_05/projectile.png` (a character's own projectile picture; without one, the
shared `assets/fighters/projectile.png` is used): a black-and-white football, 16×16 per drawing,
3 drawings side by side, each turned a little further (it spins, 4 ticks per drawing, toward its
flight direction). In the 64 px style (outline, shading), drawn at ¾ (12 game px), centered on the
ball's position.

Michael's kick (`side_special`, 4 drawings) is his own: kicking leg back, swinging through,
leg up high in front (the follow-through), back to standing.

### Michael's hand

`assets/fighters/slot_05/hand.png`: his summoned hand, a giant **white glove** drawn by the 64 px
generator (white with grey shading, a rolled cuff, the same outline as the bodies), seen from the
side, palm down, fingers pointing forward, cuff at the back. Two drawings side by side, 56×44
each: **open** (hovering: fingers close together, fanning out slightly, knuckle creases, the
thumb hanging below) and **flat** (slamming: fingers together, palm flat on the bottom row). The palm's bottom center
is at the bottom center of the drawing; drawn at ¾ like the fighters, mirrored to Michael's
facing. While hovering it bobs 1 px every 8 ticks, and a shadow (a dark ellipse) on the floor
below it shows where it will land.

Michael's summon pose (`neutral_special`, 4 drawings) is his own: arm thrown forward and up,
palm open.

### Michael's camera flash

His own strip, `assets/fighters/slot_05/fighter_camera_flash.png` (5 drawings, made by
`tools/sprites/characters/michael.py`): bending forward with the phone going down; bent over his
knees, the front arm straight, reaching down so the phone is just above the floor in front of his shoes,
pointing up (aiming), the back arm out behind; the same with the flash lit (eyes shut); still
aiming; straightening up. Shown: drawing 0 for frames 1–6, 1 for 7–12, 2 for the flash
(13–16), 3 for 17–28, 4 for 29–36.

The phone: a small black phone (3×6) held upright in his front fist, its back to us, its camera
lens and flash on the top edge (the flash grey; white in the flash drawing).

The game draws the flash itself (presentation only) from the phone's flash, at (13.1, −2.6)
from his feet (facing right): on the first active frame a white starburst (8 rays) that shrinks
over 8 ticks, and a pale white cone of light from the phone up to the top of the hitbox, fading
out over those 8 ticks.

## On the character select

The signature move when locked in ([menus](../menus.md#signature-moves)): **His camera flash** (his own `camera_flash` strip, the down special's drawings at match timing: 6, 6, the flash 4, 12, 8), the last drawing held 14 ticks more. On the flash drawing his phone's flash goes off as in the match: the starburst and the cone of light, fading over 8 ticks (`FlashSelectExtra`, `characters/michael/flash_select_extra.gd`, drawn with `FlashAbility.draw_flash()`).
