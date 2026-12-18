---
name: trailer-project
description: "Brawl-E3-style trailer for Super MMS Bros, built scene by scene in tools/trailer/ — read tools/trailer/README.md first"
metadata:
  type: project
---

Since 2026-12-17 the user and Claude are making a trailer that copies the Super Smash Bros. Brawl
E3 trailer's cuts and audio (0:00–1:39.7) with our characters. Everything (plan, casting, scene
status, commands, decisions) is in `tools/trailer/README.md` — read it before continuing.
Scenes 1–6 approved; 7–12 made alone; the user liked the whole (2026-12-17) and asked for 5 changes: Stig shoots orbs like Pit's arrows, Michael's hands rain from above, Pia inflates like Wario, a smack sound when the sign hits the logo (all done), and optionally more camera movement (not done; "already ok"). Round 2 (2026-12-18, done): Mads footage only where he lands hits, Mads dodges orbs (end of scene 7, scene 8 dash), frozen frames under every name card, Sjippepigen's jump rope + card/platform fixes, uneven face wall. Uncommitted until the user asks. `python3 join.py` builds trailer.mp4 + trailer_compare.mp4. Claude worked **alone without approvals** (user's
instruction 2026-12-17): render, self-check stills, next scene; finally join into
`out/trailer.mp4`, then commit `tools/trailer/` on main and push (user agreed). Keep context lean.
A throwaway worktree `../SuperMMSBros-trailer4p` (branch `trailer-4p`) holds temporary
4-player game changes for footage — never merge it; delete it when the trailer is done.

**Why:** the work spans several chats; the README is the handoff.
**How to apply:** update the README scene table after each scene. See [[hands-on-building]].
