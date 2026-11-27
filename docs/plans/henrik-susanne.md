# Henrik: side special — Susanne

Design: [henrik.md](../specs/characters/henrik.md) (Side special — Susanne; Pointing and Susanne).

1. Tests first: `tests/test_henrik_susanne.gd` — data, startup → charge → release phases, tap vs
   full charge (distance, damage), the uppercut launches up and forward, one hit per fighter, shield
   blocks, one Susanne at a time, a hit during the charge cancels her, she goes on a KO.
2. `characters/henrik/susanne_data.gd`, `susanne_ability.gd`, `susanne.gd`; `moves/side_special.tres`,
   `susanne.tres`, `susanne_uppercut.tres`; `moveset.tres` points at the new side special.
3. Sprites in `tools/sprites/characters/henrik.py`: his `side_special` pointing poses (with a
   finger) and `susanne.png`; the menace strip from the user's GIF (not in git); regenerate `slot_06`; rebuild the Sprites artifact.
4. Full test suite headless; the user playtests.
