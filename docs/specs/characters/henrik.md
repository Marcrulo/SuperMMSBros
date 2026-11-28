# Henrik

Henrik's own moves and drawings. The shared rules are in [moves](../moves.md)
and the [art guide](../art-guide.md).

## Henrik — guitar

Henrik carries an acoustic guitar on his back (see [art guide](#look)). Three moves swing it and
his down special plays it; he also swings it in his other tilts and aerials ([weapon
normals](../moves.md#weapon-normals): the same timing and hit values as the default's, the hitbox
out to where the guitar is drawn). Everything else is the default move set, with the guitar staying
on his back.

| Move | Frames | Hitbox center, size | Damage | Base, growth | Angle | Direction | Idea |
|---|---|---|---|---|---|---|---|
| Jab | 4 / 3 / 7 (14) | (18, −10), 20×12 | 3 | 120, 0.8 | 30° | FACING | Light, quick low swing, holding the neck halfway down (choked up); a little more reach than a punch |
| Side tilt | 7 / 3 / 10 (20) | (29, −16), 24×12 | 7 | 160, 1.3 | 35° | FACING | Light swing at arm's length, holding the end of the neck: long reach, a bit weaker than the default kick |
| Neutral special | 3 / 4 / 10 (17), charge 60 | (20, −30), 40×20 | 8 + 14 × charge | 200 + 200 × charge, 1.85 | 45° | FACING | Charged overhead swing: he raises the guitar behind his head while charging, then brings it over his head and down in front, hitting above and in front |

The hitboxes cover where the guitar is drawn in each move's strike drawing (jab reaches 28 px,
side tilt 41, the overhead swing 40 and up to 42 px above the feet). His charge glow is on the
raised guitar's body, `charge_glow` (−21, −45).

**Down special — speaker jam** (`down_special.tres` with `ability` → `SpeakerData`): Henrik
swings his guitar round to the front and plays; a loudspeaker pops up on each side of him and
blasts whoever stands next to them away to the side on every beat.

- **On the ground:** 12 frames of startup (the guitar comes round from his back; no hitbox of his
  own). On frame 12 his move becomes the phase `speaker_jam` and two speakers appear, one on each
  side, their centers 26 px (`offset`) left and right of his x, standing on his feet's height.
- **In the air:** the default dive (with its spike); landing turns it into the jam's startup (from
  frame 0) instead of the ground burst.
- **The jam** lasts 72 ticks (`jam_frames`) and then 12 more (`end_frames`, lowering the guitar)
  before he can act. He stands still (slides to a stop) and can be hit; a hit (or a KO) ends the
  jam at once.
- **Beats:** on jam ticks 6, 24, 42 and 60 (`first_beat` 6, then every `beat_every` 18 while
  under `jam_frames`) each speaker blasts for 4 ticks (`blast_frames`): a hitbox from the
  speaker outward (center (20, −12) from the speaker's foot, 52×24, mirrored for the left speaker,
  so it starts 6 px inside the speaker: someone touching Henrik is hit). The hit (`blast`, a
  `MoveData`): damage 3, base 230, growth 0.6, angle 15°, always launched away from Henrik (the
  speaker's side). Each blast hits each fighter at most once; a shield blocks it. Each beat makes
  the `burst` sound (`Match.owner_sound`).
- **The speakers go:** once the jam's 72 ticks are over, or as soon as his jam ends early (hit,
  KO), they stop blasting and sink into the floor over 8 ticks (`sink_frames`). They aren't solid
  and can't be hit. Gone with him on a KO and on `Match.reset()`.
- **Data:** `SpeakerData`: `offset` 26, `jam_frames` 72, `end_frames` 12, `first_beat` 6,
  `beat_every` 18, `blast_frames` 4, `sink_frames` 8, `blast` (`MoveData`, the hitbox and hit
  above). His own `down_special.tres`: startup 12, active 0, recovery 1 (never reached: the jam
  starts on frame 12), `dive_speed` 360 (the air dive's).

**Up special — moustache lasso** (`up_special.tres` with `ability` → `MoustacheData`,
`moustache.tres`): exactly [Sjippepigen's lasso](sjippepigen.md#sjippepigen--jump-ropes), with
his moustache as the rope. The same move (6 / 0 / 0) and the same numbers: on frame 6 a free
**ledge** in reach (`ledge_range` 100) → pulled to it over 12 ticks and hangs; else the nearest
**opponent** that can be hit, within 100 px (`grab_range`) and not behind him → held and reeled in
over 12 ticks to 16 px in front of his feet, then hit (`moustache_hit.tres`: damage 7, base 160,
growth 1.0, angle 45°, forward), and he pops up at 260 px/s, `HELPLESS` once he stops rising;
else **a miss**: the moustache shoots out toward 100 px at 45° up and forward and back over 18
ticks while he falls. `MoustacheData` is a `VineData` (`length` 140, `swing_degrees` 60,
`swing_frames` 30, `pull_frames` 12, `reel_frames` 12, `reel_to` (16, 0), `pop_speed` 260, `swing`
false, `miss_frames` 18) plus the look below; `MoustacheAbility` is the `VineAbility` drawn as his
moustache.

**Side special — Susanne** (`side_special.tres` with `ability` → `SusanneData`,
`susanne.tres`; after Zelda's Phantom): Henrik points straight ahead and his secretary **Susanne**
appears, rushes forward and throws an uppercut that launches whoever she reaches upward. Holding B
charges it: the longer he points, the farther she goes and the harder she hits.

- **Startup:** 6 frames (he raises his arm to point; the default turn window applies, so it fires
  where you hold). On ground and in the air (the usual movement and gravity of a move).
- **Charging** (phase `susanne_charge`): he holds the point while B is held, up to `charge_frames`
  45 ticks; letting go, or reaching 45, releases with charge = ticks / 45 (0…1). A tap releases on
  its first tick (charge 0). A hit during the charge ends it: no Susanne.
- **The release** (phase `susanne_point`): he keeps pointing for `point_frames` 18 ticks, then he's
  free (Susanne carries on by herself). On the release tick Susanne appears `appear_offset` 12 px in
  front of his feet (at his feet's height, ground or air), facing his way.
- **Susanne** (`Susanne`, a `MatchEntity`): she glides forward for `glide_frames` 10 ticks (easing
  out) to `reach_min` 32 + (`reach_max` 112 − 32) × charge px in front of where he stood, winds up
  `windup_frames` 5 ticks, punches for `punch_frames` 4 ticks, then fades out over `fade_frames`
  12 ticks and is gone. She floats: no gravity, not solid, can't be hit, passes through everything.
  Only her punch hits.
- **The uppercut** (`uppercut`, `susanne_uppercut.tres`): hitbox center (10, −24) from her feet
  (mirrored to her facing), 26×40. Damage 8 + 8 × charge (`charge_damage`), base 200 + 120 × charge
  (`charge_knockback`), growth 1.3, angle 80° (up and a little forward), toward her facing side.
  It hits each fighter at most once; a shield blocks it. Her punch makes the `burst` sound
  (`Match.owner_sound`).
- **One Susanne at a time:** while she's out, side special does nothing (like the default
  projectile). She goes with him on a KO and on `Match.reset()`.
- **Data:** `SusanneData`: `charge_frames` 45, `point_frames` 18, `appear_offset` 12, `reach_min`
  32, `reach_max` 112, `glide_frames` 10, `windup_frames` 5, `punch_frames` 4, `fade_frames` 12,
  `uppercut` (`MoveData`). His own `side_special.tres`:
  startup 6, active 0, recovery 1 (never reached: the charge starts on frame 6).

Files: `characters/henrik/moves/` (`moveset.tres` + `jab.tres`, `side_tilt.tres`,
`neutral_special.tres`, `down_special.tres`, `speakers.tres`, `speaker_blast.tres`,
`up_special.tres`, `moustache.tres`, `moustache_hit.tres`, `side_special.tres`, `susanne.tres`,
`susanne_uppercut.tres`); `characters/henrik/speaker_data.gd`,
`speaker_ability.gd`, `speaker.gd`, `moustache_data.gd`, `moustache_ability.gd`,
`susanne_data.gd`, `susanne_ability.gd`, `susanne.gd`.

### Sounds

His own sound ([character sounds](../sound.md#character-sounds)), in `characters/henrik/sounds/`:
an acoustic C chord as the speaker jam starts (`strum.wav`, cut to 1.4 s; `SpeakerData.sound`,
played as the `speaker_jam` phase starts). The beats keep the `burst` sound.

## Look

### Weapon and own drawings

- **Henrik's guitar:** acoustic, natural wood top with a dark sound hole, a brown neck and
  headstock, about 35 px long. On his back it's slung close: the body pressed against his back,
  the neck rising behind his head on the back side. In jab, side tilt and the neutral special his own poses swing it (held
  by the neck); in every other animation it stays on his back.
- His move hitboxes are fitted to where the guitar is drawn in the strike drawing (see
  [moves](#henrik--guitar)).
- **Playing pose** (his own `down_special`, 5 drawings): 0 the guitar swung round in front (startup);
  1 and 2 playing — the guitar across his belly, held with the front (near) fist on the sound hole,
  strumming (1 high, 2 low), the neck pointing forward and up; the far arm reaches forward from
  behind his body, so only its fist shows, fretting the neck past his chest (two arms only);
  3 the beat — a big downstroke, leaning back, head up;
  4 lowering it (the end). In the game: drawing 0 for the startup; in the jam drawing 3 while a
  blast is out, otherwise 1 and 2 swapping every 4 ticks; drawing 4 for `end_frames`.

### Henrik's moustache lasso

The game draws it (no own drawings: the default `up_special` pose, its last drawing, arms up, as
for the vine). **Two strands**, one from each corner of his moustache — (1, −22) and (5, −22)
from his feet, facing right (`strand_starts`; on his face's moustache row, ¾ of frame px) — run
out to the same tip (where the vine would end: the ledge corner, the caught fighter's middle, or
the miss's reach) and twist round each other on the way: each is pushed sideways by
`wave_amplitude` 2.5 px × sin(2π × distance / `wave_length` 20 px) × sin(π × how far along),
the two in opposite phase, so they cross every 10 px and meet at both ends. Each strand is a 1 px
line (`strand_width`) in his beard's brown (`hair` (128, 96, 56)) over a 3 px dark outline
(`outline_width`, the vine's dark), and is **hairy**: every
`hair_every` 4 px a 2 px tuft (`hair_length`) sticks out to alternating sides, slanted back toward
his face, in `hair_light` (164, 128, 80).

### Pointing and Susanne

- **Pointing** (his own `side_special`, 4 drawings): he points with his **far** arm, his body
  twisted into it like Jotaro — the far arm reaches straight out from behind his torso (in its
  usual shaded colors), and the near arm swings back past his hip. 0 raising the far
  arm; 1 pointing — the far arm straight out ahead at shoulder height, a 2 px index finger past
  the fist, chin up, visibly leaning back 3 px over a front foot planted ahead (shown while
  charging); 2 the release — the same point, arm stretched further, leaning back 4 px; 3 lowering the arm. The guitar stays on his back. In the game: 0
  for the startup, 1 while charging, 2 for the first 10 release ticks, then 3. Nothing shows
  how far the charge has got.
- **Menace effect** (`assets/fighters/slot_06/menacing.png`, 8 frames of 25×40 game px, made from
  the user's own GIF by `tools/sprites/characters/henrik_menacing.py`): purple "ゴゴゴ" lettering
  floating behind his back, its middle 26 px behind and 30 px above his feet (never mirrored),
  looping at 6 ticks a frame, drawn in front of everything on the stage (platforms and fighters
  included; z 50, like the KO blast, by a `MenaceLayer` child of his visuals) from the raised arm through the charge to the end of
  the release drawing — the same however long he charges. The GIF's license is unknown, so like
  the stage music the strip is not in git (`.gitignore`); without it the effect is simply left out.
- **Susanne** (`assets/fighters/slot_06/susanne.png`, 4 drawings of 64×64, drawn like a fighter: ¾,
  bottom center on her feet, mirrored to her facing): the shared body, slim, in a skirt — grey
  hair, slightly long (just past her shoulders), no glasses, a burgundy skirt suit (blazer and skirt) over a white blouse, dark
  shoes. Drawings: 0 floating ready (guard), 1 the windup (crouched, fist low in front), 2 the
  uppercut (front fist up high in front of her head, leaning in, rising on her front foot), 3 the
  follow-through (arm coming down). In the game: 0 gliding, 1 winding up, 2 punching, 3 after.
- **Her aura:** she's summoned, not really there: drawn with a soft violet outline (her drawing,
  tinted (180, 120, 255) at half strength, 1 px out on each side, behind her) and fading in over
  her first 4 ticks and out over `fade_frames`.

### Henrik's speakers

`assets/fighters/slot_06/speaker.png`, 2 drawings of 24×32, drawn at ¾ (18×24 game px) with the
bottom center on the speaker's foot: a black loudspeaker cabinet (dark grey with a lighter top
edge and the usual dark outline, small silver corner caps), seen from the front: a small round
tweeter near the top, a big woofer below (dark surround ring, grey cone, dark dust cap in the
middle). Drawing 0 at rest, drawing 1 on the beat (the woofer cone pushed out: lighter and 1 px
bigger). The colors are fixed (not per character). Shown on drawing 1 while a blast is out.

The game draws the sound: while a blast is out, 3 arcs (`)` shapes, white with a dark edge)
spread out from the woofer away from Henrik across the blast's hitbox. Popping up it rises out of
the floor over 4 ticks; sinking, it goes back down. Drawn behind the fighters, in front of the
stage.

## On the character select

The signature move when locked in ([menus](../menus.md#signature-moves)): **Jamming** (his `down_special` strip), without the speakers: swinging the guitar round 10 ticks, strumming (1, 2, 1, 2) 4 ticks each, the beat 10, strumming 1, 2, the beat 10, lowering it 10.
