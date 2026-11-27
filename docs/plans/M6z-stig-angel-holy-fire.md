# M6z — Stig: holy fire (Side+B) and angel form (Up+B)

Design: [Stig's spec](../specs/characters/stig.md#side-special--holy-fire). Stig-only: two
abilities in `characters/stig/`, no shared files.

1. **Tests first:** `tests/test_stig_holy_fire.gd` (data, cast, steering, release / max age /
   contact explosions, damage growing with flight time, one hit per fighter, fizzling when he's
   hit, one at a time, slow sink and once per air stay) and `tests/test_stig_angel.gd` (data,
   still while transforming, flying in 8 directions without gravity, hover, helpless after in the
   air / free on the floor, cooldown, hit ends it). Update `test_stig.gd` (side and up special are
   his own now).
2. **Holy fire:** `HolyFireData` (numbers + the weak/strong explosion `MoveData`),
   `HolyFireAbility` (replaces the side special's projectile; at the startup frame adds the ball
   and switches to phase `holy_fire`; passes K/up/down to the ball each tick; ends 18 ticks after
   the explosion), `HolyFire` (`MatchEntity`: ball → explosion, drawing only reads). Pray strip +
   halo while praying (halo drawing shared with `HaloSelectExtra` through a static function).
3. **Angel:** `AngelData`, `AngelAbility` (replaces the up special's boost; startup hangs still,
   phase `angel_flight` steers in 8 directions, then the launched up special / free; cooldown
   counted in `end_step`). Presentation: a blank strip hides his drawing, `draw()` draws
   `angel.png` centered on his body, growing in with a flash; a puff when he turns back.
4. **Sprites:** `angel.png` in `tools/sprites/characters/stig.py` (`extra_files`), small 3D
   renderer of eyed bands + flame ring. Regenerate slot_07, check every drawing, add viewer
   EXTRAS + game captures, republish the Sprites artifact.
5. Full suite headless, then the user playtests (`--char=stig`).
