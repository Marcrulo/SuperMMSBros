---
name: trailer-project
description: "Brawl-E3-style trailer for Super MMS Bros, built scene by scene in tools/trailer/ — read tools/trailer/README.md first"
metadata:
  node_type: memory
  type: project
  originSessionId: 59f3c956-14dd-42e4-9196-7ab3bf47b6d2
  modified: 2026-12-17T08:56:34.533Z
---

Since 2026-12-17 the user and Claude are making a trailer that copies the Super Smash Bros. Brawl
E3 trailer's cuts and audio (0:00–1:39.7) with our characters. Everything (plan, casting, scene
status, commands, decisions) is in `tools/trailer/README.md` — read it before continuing.
Scenes 1–3 approved; scene 4 (gameplay montage) in progress. Uncommitted (user hasn't asked to
commit). A throwaway worktree `../SuperMMSBros-trailer4p` (branch `trailer-4p`) holds temporary
4-player game changes for footage — never merge it.

**Why:** the work spans several chats; the README is the handoff.
**How to apply:** render one scene at a time, give the user `out/<scene>.mp4` + `_compare.mp4`,
wait for approval before the next. See [[hands-on-building]].
