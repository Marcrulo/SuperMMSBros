# Nina's up special — baby launch

Spec: [nina.md#up-special--baby-launch](../specs/characters/nina.md#up-special--baby-launch).
Branch `char/nina`. No shared files change.

## Approach

Keep the default jump boost (the Fighter's own launch on frame `startup`) and plug in a
`BabyAbility` that only adds the baby: it notices the launch in `after_tick` and adds a `Baby`
entity in `spawn_entities`. Nina's own `up_special.tres` is the default one with `active` 0 (no
body hitbox) and the baby's hit, start point and speed. Considered: a full replacement phase like
Kim's ladder (more code, the same launch); the baby as a body hitbox under her (it wouldn't fall
away from her).

## Steps

1. Spec section (done) and this plan.
2. Tests first, `tests/test_nina_baby.gd`: the data matches the spec; she launches like the
   default and becomes HELPLESS; one baby appears on the launch tick below her feet and falls,
   speeding up; Nina's body never hits; the baby hits a fighter below (8 %, launched down and
   away) once and is gone; a shield blocks it; it stops on the floor, can't hit there, and is gone
   after `cry_ticks`; once per stay in the air.
3. `BabyData`, `BabyAbility`, `Baby` (entity, draws itself), `baby.tres`, Nina's `up_special.tres`
   and the move set pointing at it.
4. Full test suite headless; the user playtests (`-- --stage=fc --char=slot_04 --hitboxes`).
