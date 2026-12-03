# Magnus

Magnus's own moves and drawings. The shared rules are in [moves](../moves.md) and the
[art guide](../art-guide.md).

## Magnus — the Avatar

Magnus bends the four elements: each special is one element. Landing a hit with each of the four
lights that element on his player card; with all four lit he goes into the **Avatar State** and
flies around the stage, untouchable. His normal attacks are the default move set. Every number
below is a starting value, tuned in playtesting.

| Special | Element | Idea |
|---|---|---|
| B | Water | Crying: tears arc out of his eyes to both sides |
| Side+B | Fire | Fireball, aimed at the nearest enemy's head in front of him, again 40 ticks after a throw |
| Up+B | Air | Fart burst: pushes everyone near him away, throws him high up, leaves a fart cloud |
| Down+B | Earth | Angry ground smash: red in the face, rocks burst up on both sides (in the air he dives first) |

### Neutral special — crying (Water)

`neutral_special.tres` with `ability` → `CryData`; phase `cry`. No charge.

- On the ground or in the air. On the ground he slides to a stop; in the air the usual air
  steering and gravity apply.
- Frames 8 / 0 / 12: the move's `startup`, then 6 pairs of tears (`pairs`), one pair every 4
  ticks (`interval`): pair *k* leaves on frame 8 + 4 × *k*; the move ends 12 frames after the last.
- A pair is two tears: one leaves his front eye flying forward, one his back eye flying backward
  (`CryData.eyes`: front, back, game px from his feet, facing right). Each starts at 200 px/s
  sideways (`projectile_speed`) and 120 px/s up (`rise_speed`) and falls with 900 px/s² of
  gravity (`gravity`): two low arcs, one each side of him, landing about 80 px away on the floor
  he stands on (a standing foe is hit from about 45 px out).
- Each tear: hitbox 8×8, damage 1.5, base 70, growth 0.25, angle 15°, launched in its sideways
  direction. Gone on a hit, a shield, the blast zone, its time (60 ticks, `projectile_lifetime`)
  or a floor it falls onto (the main platform or a pass-through platform); it rises through
  them. Tears already out keep flying when he's hit (a KO removes them).

### Side special — fireball (Fire)

`side_special.tres` with `ability` → `FireballData`.

- On the ground or in the air, turning toward the held direction first (like the default side
  special). Frames 10 / 0 / 12; the fireball appears on frame 10 at (16, −14).
- **Aimed:** when it appears it flies straight at the **head** of the nearest other fighter (not
  KO'd) that is in front of him (the side he faces) and in range: no farther from where it appears
  than it can fly (speed × lifetime = 390 px). The head is the middle of the top of the hurtbox,
  `head_from_top` (0.15) of the hurtbox's height down from its top (standing: 4 px below the top,
  the middle of the drawn head). It aims where the head is on that tick and keeps that line. With
  nobody in range it flies straight ahead.
- It flies at 260 px/s for at most 90 ticks; hitbox 12×10, damage 5, base 95,
  growth 0.75, angle 30°, launched toward the side it flies to. Gone on a hit, a shield, the blast zone
  or its time; it flies through the stage.
- **Throw cooldown:** Side+B throws again 40 ticks after his last fireball (the [throw cooldown](../moves.md#side-special--projectile)), even
  while that one is still out.

### Up special — fart burst (Air)

`up_special.tres` with `ability` → `FartData`: the default up special (jump boost, then
`HELPLESS`, once per stay in the air) with stronger numbers, and a fart.

- Launch speed 440 px/s (default 360), drift 90.
- The burst: on frames 5–16 a wide hitbox around him, (0, −16), 56×40, damage 4, base 250,
  growth 0.6, angle 40°, AWAY — it blows everyone near him away from him.
- **The fart cloud:** on frame 4 (his last tick before the launch: the fart is what throws him
  up) a `FartCloud` is left where his behind is
  (`FartData.offset` (−5, −8), facing right): it hangs there for 45 ticks (`cloud_ticks`),
  growing and drifting up a little as it fades. Only a look: it hits nobody (the burst above is
  the hit).

### Down special — angry earth smash (Earth)

`down_special.tres` with `ability` → `AngryData` (only his look) and the default
`down_special_dive.tres`: the default down special (in the air a dive that spikes, then the burst
on landing) with his numbers. He's furious through all of it (the look is below).

- The burst: hitbox (0, −10), 58×18 (a little wider than the default 56×18), damage 10, base 200, growth
  1.5, angle 80°, AWAY. The dive is the default one.

### The elements on his card

- An element **lights** when a hit of its special **lands** (not blocked by a shield): any
  tear (Water), the fireball (Fire), the fart burst (Air), the dive or the burst (Earth).
  It stays lit until the Avatar State ends — also when he's KO'd.
- At the start of a match (and at a reset) all four are dark.
- His player card shows four small icons (`ElementBadge`), dark when not lit, in the element's
  color when lit: water (blue drop), fire (orange flame), air (pale swirl), earth (green-brown
  block). During the Avatar State all four flash.

### Avatar State

When all four elements are lit, the next tick he's **free to act** (idle, running, crouching, in
the air, or helpless) he goes into the Avatar State (`AvatarAbility`, on the move set's own
`ability` → `AvatarData`):

1. **Rise** (phase `avatar_rise`, 60 ticks, `rise_frames`): he freezes in place (no movement,
   no gravity) and can't be hit. His eyes glow and the four elements appear around him one by
   one.
2. **Flight** (phase `avatar_fly`, 480 ticks, `fly_frames`): he flies freely, like Super Sonic:
   - No gravity. The held direction (left/right, up, down) sets where he flies: velocity moves
     toward that direction × 300 px/s (`fly_speed`) at 1800 px/s² (`fly_accel`); with nothing
     held he slows to a stop (also at `fly_accel`). Diagonals are as fast as straight lines.
     He faces the way he flies sideways.
   - He can't be hit, and he collides with the stage like anyone (he can't fly into the main
     platform; pass-through platforms let him through from below). He can't leave a box 24 px
     inside the blast zone (`edge_margin`), so he can't KO himself.
   - **Touching hurts:** a hitbox over his whole body, (0, −16), 32×36: damage 8, base 300, growth
     1.2, angle 45°, AWAY (`fly_hit`). It hits the same fighter again every 30 ticks
     (`rehit_frames`).
   - No attacks, specials, shield, jumps or ledge grabs during the flight.
3. **End:** after the flight he falls normally (state AIR) with his double jump, up special and
   air dodge back, and all four elements go dark again.

The four elements swirl around him during rise and flight (the look is below).

### Sounds

His own sounds ([character sounds](../sound.md#character-sounds)), in `characters/magnus/sounds/`:

- **Fireball:** a fire whoosh as it appears (`fire.wav`; `FireballData.sound`, through
  `Match.owner_sound`).
- **Fart burst:** a fart as the cloud comes out (`fart.wav`; `FartData.sound`, through
  `Match.owner_sound`).
- **Avatar State:** the rise hums with the `charge` loop (it stops when the rise ends); the flight
  starts with `boost` and then loops a wind whistle for as long as it lasts (`wind.wav`;
  `AvatarData.fly_sound`, a [loop](../sound.md#loops) on the `avatar_fly` phase).

### Files

`characters/magnus/moves/` (`moveset.tres`, `neutral_special.tres`, `cry.tres`,
`side_special.tres`, `fireball.tres`, `up_special.tres`, `fart.tres`, `down_special.tres`,
`angry.tres`, `avatar.tres`, `fly_hit.tres`); scripts `cry_data.gd`, `cry_ability.gd`, `tear.gd`,
`fireball_data.gd`, `fireball_ability.gd`, `fireball.gd`, `fart_data.gd`, `fart_ability.gd`,
`fart_cloud.gd`, `angry_data.gd`, `angry_ability.gd`, `avatar_data.gd`, `avatar_ability.gd`,
`element_badge.gd`. Tests `tests/test_magnus*.gd`.

## Look

- **Run:** the Naruto run — body leaning far forward, head low and forward, both arms stretched
  straight back behind him, legs taking long strides (his own `run` strip, 6 drawings).
- **Crying:** his own `cry.png` strip (4 drawings): 0 the lip starts to wobble (head a little
  down, arms hanging, eyes shut tight); 1 and 2 wailing, swapped every 4 ticks while the tears
  come (head tipped back, mouth wide open, fists clenched at his sides, a bob between them); 3 a
  sniffle (as 0). In all of them his eyes are squeezed shut behind his glasses and light-blue
  tear streaks run down both cheeks. The tears are drawn by the game: small blue drops with a
  light highlight and a dark outline, pointed back along their flight.
- **Fireball:** his side special drawings; the fireball is drawn by the game: a flickering
  orange ball with a yellow core and a short tail, the tail trailing behind it along its line.
- **Fart burst:** his up special drawings. The cloud is drawn by the game: five overlapping
  puffs, sickly yellow-green with a darker olive edge, swelling from small to about twice the
  size and rising a few px as they fade out, and three small stink lines curling up above it.
- **Angry earth smash:** his own `angry.png` strip (6 drawings: the 5 down special drawings,
  then the dive drawing), the same poses with an angry face: the whole face flushed red, brows
  slanting down to the middle over his glasses, eyes narrowed to a glare, teeth gritted with the
  mouth corners pulled down, and a red anger mark on his hair. While the burst is out,
  brown-grey rocks jut up out of the floor on both sides of him (drawn by the game).
- **Avatar State:** his own `avatar.png` strip (2 drawings): drawing 0 for the rise — upright
  and tall, arms spread low at his sides, legs together; drawing 1 for the flight — leaning far
  into the flight, arms back, legs trailing. In both his eyes glow (the whole eye pale cyan-white,
  behind his glasses), and the game draws a glow over each eye (`AvatarData.rise_eyes` /
  `fly_eyes`, game px from his feet, facing right): a soft pale-cyan halo (radius about 3 px)
  with a bright white-cyan core, pulsing a little (a cycle every 20 ticks); during the rise it
  fades in over the first 15 ticks. A faint pale-blue glow surrounds him.
- **The elements around him (Avatar State):** drawn by the game, the real elements swirling round
  him, not icons. Three long tapering ribbons, each racing round its own tilted ring around the
  middle of his body (long radius 26 px = `AvatarData.orbit_radius`, a turn every 60 ticks =
  `orbit_ticks`), seen at a slant, so each passes in front of him and then behind him:
  - **Water:** a rippling blue stream with a pale core line and white glints, tilted one way.
  - **Fire:** a flame trail tilted the other way: dark-red edge, orange body, yellow core, small
    flickering tongues streaming off its tail.
  - **Air:** pale white wind streaks with a soft see-through blue-grey edge, on a wider, flatter
    ring: two thin lines that break into dashes.
  - **Earth:** six chunky grey-brown rocks floating around him on their own ring, each tumbling
    and bobbing a little.
  During the rise they appear one by one (water, fire, air, earth, every 15 ticks): a ribbon grows
  out from its head; the rocks lift into place. Parts of the rings on the far side are drawn
  behind him.

## On the character select

The signature move when locked in ([menus](../menus.md#signature-moves)): **Runs in place:** his `run` strip, 5 ticks a drawing, three times round (90 ticks).
