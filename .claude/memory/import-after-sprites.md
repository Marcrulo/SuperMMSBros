---
name: import-after-sprites
description: "After regenerating sprite PNGs, run `godot --headless --path super-mms-bros --import` before playtesting or capturing frames — the game otherwise shows the stale imported copies"
metadata:
  node_type: memory
  type: feedback
  originSessionId: d3201958-8597-4749-9dd3-73241b013e6f
  modified: 2026-11-28T07:09:53.303Z
---

Regenerating fighter strips (tools/gen_fighter_sprites64.py) only rewrites the .png files; the game draws the imported copies in `.godot/`, which update only on `--import` or when the editor opens. Running the game with `godot --path` alone shows the OLD drawings.

**Why:** on 2026-11-28, Kim's new arm-swing drawings weren't imported, so the in-game tools (placed for the new arms) floated away from his old arms; the user reported the tools as "disconnected from his hand".

**How to apply:** after any sprite generation, run `--import` (in that worktree) before handing over for playtest and before game-frame captures (tools/sprite_viewer/*_capture.gd). Pairs with [[check-every-frame]] and [[update-sprite-artifact]].
