---
name: trailer-project
description: "Brawl-E3-style trailer for Super MMS Bros, built scene by scene in tools/trailer/ — read tools/trailer/README.md first"
metadata:
  type: project
---

Since 2026-12-17 the user and Claude are making a trailer that copies the Super Smash Bros. Brawl
E3 trailer's cuts and audio (0:00–1:39.7) with our characters. Everything (plan, casting, scene
status, commands, decisions) is in `tools/trailer/README.md` — read it before continuing.
Scenes 1–6 approved; 7–12 made alone and the full `out/trailer.mp4` joined 2026-12-17, awaiting the user's review of the whole. Claude worked **alone without approvals** (user's
instruction 2026-12-17): render, self-check stills, next scene; finally join into
`out/trailer.mp4`, then commit `tools/trailer/` on main and push (user agreed). Keep context lean.
A throwaway worktree `../SuperMMSBros-trailer4p` (branch `trailer-4p`) holds temporary
4-player game changes for footage — never merge it; delete it when the trailer is done.

**Why:** the work spans several chats; the README is the handoff.
**How to apply:** update the README scene table after each scene. See [[hands-on-building]].
