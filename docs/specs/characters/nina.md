# Nina

Nina's own moves and drawings. The shared rules are in [moves](../moves.md)
and the [art guide](../art-guide.md).

## Nina — existentialism

Nina's specials are all her own (neutral, side, up and down); everything else is the default
move set.

**Neutral special — painting smash** (`neutral_special.tres` with `ability` → `PaintingData`):
the charged overhead swing of [Henrik's guitar](henrik.md#henrik--guitar), with a framed painting
she smashes over the opponent, breaking it.

- **Same move as Henrik's:** the default charge (hold B up to 60 ticks, `charge_frames`), then
  3 / 4 / 10 (17) frames, damage 8 + 14 × charge, base 200 + 200 × charge, growth 1.85, angle 45°,
  FACING. The poses are his (raised behind her head while charging, brought over her head and down
  in front). The hitbox covers where the painting is drawn in the strike drawing: center
  (13, −30), 26×20 (the painting reaches 26 px ahead and 40 px up, shorter than the guitar).
- **The painting is only there for this move:** it appears in her hands as the charge starts and
  is gone when the move ends. It isn't on her back the rest of the time.
- **It breaks on a hit:** the first time the swing's hit lands (not on a shield or a miss) the
  painting breaks. From that tick the move shows the broken painting (`fighter_neutral_special_broken.png`,
  the same 4 poses with the canvas torn through the middle and the frame's far side snapped off),
  and a `PaintingShards` entity bursts out of the hit point: bits of gold frame and canvas fly
  out (mostly forward and up), fall, and fade over 36 ticks. A whiff or a shielded hit leaves the
  painting whole. The next neutral special has a new painting. Breaking changes nothing in the
  fight (the hit is the same either way); it's only what's drawn.
- **Charge glow** on the raised painting, `charge_glow` (−13, −31).
- **Data:** `PaintingData` (no numbers of its own: the move's numbers are in
  `neutral_special.tres`).

Files: `characters/nina/moves/neutral_special.tres`, `painting.tres`;
`characters/nina/painting_data.gd`, `painting_ability.gd`, `painting_shards.gd`.

**Side special — letter volley** (`side_special.tres` with `ability` → `LetterData`; phase
`letters`): she shoots the letters of **E-K-S-I-S-T-E-N-T-I-A-L-I-S-M-E** (16, `text`) out of her
hands, one after the other, each flying straight ahead.

- **Start:** Side+B on the ground **or in the air**. She turns toward the held direction first,
  and the volley goes that way.
- **Frames:** 10 / 0 / 16 (the move's `startup`, `active`, `recovery`). Letter *k* (0 = E) leaves
  on frame 10 + 6 × *k* (`interval` 6), so the last E is on frame 100 and the move ends on frame
  116. No hitbox of her own.
- **Direction locked:** her facing can't change until the move ends (no turning, however she
  steers).
- **She can still move around:** held left/right steers her the whole time. On the ground she walks
  at half her run speed (`walk_scale` 0.5, with her ground acceleration; walking off an edge makes
  her fall); in the air she steers and falls as usual (air speed, gravity, fast fall). Landing
  from the air doesn't end it. She can't attack until it ends.
- **Jump:** pressing jump launches her without ending the move: a ground jump (full height,
  `jump_velocity`) or, in the air, a double jump while she has one left (`double_jump_velocity`,
  sideways speed from the held direction, one double jump used). She keeps shooting, her facing
  stays locked, and she steers in the air as above. With no double jump left the press does
  nothing.
- **Cancel:** pressing shield (shielding on the ground; an air dodge in the air while it's
  available) **ends the move on that tick** and does what the press asks, as if she had been
  standing free: the shield (from which roll and spot dodge work as usual), the roll or spot
  dodge when pressed together with the shield, or the air dodge. A press that can't do anything
  (air dodge used, shield broken) does nothing and the volley goes on. The letters already out
  keep flying; no more come.
- **Hands:** the letters leave alternately from her front hand (`hand` (14, −16), the move's
  `hitbox_center`) and her back hand (`back_hand` (4, −12)), starting with the front hand. Positions
  scale with her size like any hitbox.
- **Each letter:** 240 px/s (`projectile_speed`), 50 ticks (`projectile_lifetime`), hitbox 8×10,
  damage 2, base 70, growth 0.4, angle 25°, launched in its flying direction. It hits once and is
  gone on a hit, a shield, the blast zone or its time. Letters already out keep flying when she's
  hit (a KO removes them). They fly through the stage.
- **No limit** on letters in the air (a second volley can follow the first).
- **Data:** `LetterData`: `text`, `interval`, `walk_scale`, `back_hand`. The letter's size, damage,
  speed and knockback are the move's own `hitbox_size`, `damage`, `base_knockback`,
  `knockback_growth`, `angle_deg`, `projectile_speed`, `projectile_lifetime`.

Files: `characters/nina/moves/` (`moveset.tres`, `side_special.tres`, `letters.tres`);
`characters/nina/letter_data.gd`, `letter_ability.gd`, `letter.gd`.

## Up special — baby launch

**Up special — baby launch** (`up_special.tres` with `ability` → `BabyData`): she shoots a baby
out under her, and the push sends her up. Her recovery, and a hit on anyone below her.

- **The launch is the default jump boost's** ([moves](../moves.md#up-special--jump-boost)): 4
  frames of startup on the ground or in the air, launched on frame 5 (−360 px/s up,
  `move_x × 80` sideways), air steering (top speed 80), `HELPLESS` once she stops rising, once
  per stay in the air. **Her body has no hitbox** (`active` 0): the baby does the hitting.
- **The baby** (a `Baby` entity) appears on the launch frame at `hitbox_center` (0, 6) below her
  feet (scaled with her size) and flies straight down: it starts at `projectile_speed` 240 px/s
  and speeds up with `gravity` (900 px/s², `BabyData`). It doesn't steer or follow her.
- **Its hit:** hitbox 12×12 (`hitbox_size`), damage 8, base 120, growth 0.7, angle −40° (down
  and away), AWAY from the baby's center. It hits once and is gone on a hit or a shield.
- **On the floor** (main or pass-through, like Magnus's tears): it stops there and lies crying
  for `cry_ticks` (30), fading over the last 12, then is gone. A lying baby can't hit anyone.
  Also gone at the blast zone, or after `projectile_lifetime` (120) ticks in the air.
- Removed when Nina is KO'd. Any number can be out (one per up special, so one per stay in the
  air in practice).
- **Data:** `BabyData`: `gravity`, `cry_ticks`. The baby's size, hit, start point and speed are
  the move's own `hitbox_size`, `damage`, `base_knockback`, `knockback_growth`, `angle_deg`,
  `direction`, `hitbox_center`, `projectile_speed`, `projectile_lifetime`.

Files: `characters/nina/moves/up_special.tres`, `baby.tres`; `characters/nina/baby_data.gd`,
`baby_ability.gd`, `baby.gd`.

## Down special — lullaby

**Down special — lullaby** (`down_special.tres` with `ability` → `SongData`; phase `song`): she
sings, and everyone near her falls asleep.

- **Start:** Down+B on the ground **or in the air** (it replaces the default burst and dive).
- **Frames:** 20 / 60 / 20 (the move's `startup`, `active`, `recovery`): 100 ticks in all. No
  hitbox, no damage.
- **She stands still:** no walking, turning, jumping or cancelling until it ends. On the ground she
  slides to a stop (ground friction); in the air her sideways speed slows the same way and she
  hovers, sinking at most `hover_fall_speed` (30 px/s; gravity brings her to it). Landing doesn't
  end it.
- **The song:** on each of the active frames (20…79), every other fighter whose hurtbox touches the
  circle of radius `radius` (56 px) around her `voice` point ((0, −16) from her feet; both scale
  with her size) falls asleep, if it can be hit at all (not KO'd, held, invulnerable or
  intangible — a dodge through it is safe). **A shield doesn't protect.** Each fighter falls
  asleep at most once per song.
- **Asleep:** the shared stun (`Fighter.stun()`): dizzy (`SHIELD_BREAK`) for `sleep_ticks` (120,
  2 s), whatever it was doing ends, its shield stays as it was. A hit wakes it (hitstun takes
  over). Asleep in the air, it falls.
- **Data:** `SongData`: `radius`, `voice`, `sleep_ticks`, `hover_fall_speed`.

Files: `characters/nina/moves/down_special.tres`; `characters/nina/song_data.gd`,
`song_ability.gd`, `sleep_mark.gd`.

## Sounds

Her own sounds ([character sounds](../sound.md#character-sounds)), in `characters/nina/sounds/`:

- **Letter volley:** she screams as it starts (`scream.wav`, cut to about the volley's length;
  `LetterData.sound`, played as the `letters` phase starts).
- **Lullaby:** she sings as it starts (`sing.wav`, cut to the song's length; `SongData.sound`, as
  the `song` phase starts).

## Look

- **The painting** (her neutral special only): a landscape in a gold frame, 20 px wide and 16 px
  tall (art px), held by the middle of its bottom bar in both hands, the picture upright when she
  holds it straight up. A 2 px gold frame (shaded, lit on its upper edge), and inside: blue sky,
  lighter at the horizon, a yellow sun top right, a small white cloud, two green hills (the far
  one darker) at the bottom. **Broken:** a jagged hole torn through the middle of the canvas (you
  see through it), a pale torn-canvas rim round the hole, and the frame's far bar snapped off with
  a jagged end. Swung with Henrik's `neutral_special_charge` and `neutral_special` poses.
- **The shards** (drawn by the game, over the fighters): 10 pieces, gold frame splinters (3×1 and
  1×3 game px, gold with a dark outline) and canvas chips (2×2: sky blue, green, off-white). Each
  starts at the hit point with its own fixed speed (no randomness), falls with gravity, and fades
  over its last 12 ticks.
- **Canvas:** her frames are 112×80 like Henrik's, so the raised painting fits.
- **Pose:** her default side special strip (4 drawings): drawing 0 then 1 while winding up, 2
  (arms thrust out front) for the whole volley, 3 for the recovery.
- **The letters** are drawn by the game, not a sprite: the letter in white with a dark outline,
  about 10 px tall, in the engine's fallback font, centered on the hitbox. The letter never turns.
- **The baby** (drawn by the game, over the fighters): about 10×8 game px, a round pink head
  (closed eyes, a tuft of brown hair) and a pale blue swaddling blanket, dark outline. Falling,
  it's upright with its arms (two pink dots) up out of the blanket; on the floor it lies on its
  back, mouth open in a cry, two light-blue tears blinking at the eyes, and fades out.
- **Pose:** the default up special pose for now.
- **Singing:** her down special strip (5 drawings): 0 a breath in (hands rising to her chest,
  eyes open) for the startup, then 1, 2, 3 swaying back, upright, forward (hands clasped at her
  chest, head up, eyes shut, mouth a round "O"), shown 1, 2, 3, 2, … 10 ticks each for the active
  frames, and 4 (hands lowering) for the recovery.
- **Notes** (drawn by the game, over her): during the active frames little pixel music notes (♪,
  a head, a stem and a flag, in four soft colors, dark outline) float out of her mouth upward and
  to both sides (never down into the floor), drifting and bobbing out to the song's radius and fading there, so you can see how
  far it reaches. A new note every 5 ticks.
- **Asleep:** the sleeper's own dizzy animation, with a `SleepMark` (an entity drawn by the game)
  over its head: three "z"s, one after another, each drifting up and to the side, growing and fading, white with
  a dark outline, for as long as it sleeps.

## On the character select

The signature move when locked in ([menus](../menus.md#signature-moves)): **Her lullaby** (her `down_special` strip): the breath in 8 ticks, then singing (drawings 1, 2, 3, 2, 1) 10 ticks each, hands lowering 10. While she sings, her music notes float out of her mouth as in the match, one every 5 ticks, but only out to 22 px so they stay on the panel (`NotesSelectExtra`, `characters/nina/notes_select_extra.gd`, drawn with `SongAbility.draw_notes()`).
