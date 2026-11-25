---
name: finish-feature
description: Finish a Super MMS Bros feature - commit all its changes (shared: commits split out), merge main into the branch, merge the branch into main, push, and remove its worktree. Use when the user asks to finish, wrap up, commit-and-merge or land a feature or character branch.
---

# Finish a feature

Lands the current feature in `main`: commit everything, merge, test, push, clean up the worktree.
Follow `CLAUDE.md` (character branches, shared files, merging back) throughout; this is the
checklist. Stop and tell the user if any step fails. Never force-push, and never delete a branch.

## 1. Find out where you are

```bash
git branch --show-current
git worktree list
```

- **Feature branch** = the branch of the folder the feature was built in (e.g. `char/michael` in
  `../SuperMMSBros-michael`, or `feat/ko-blast` in `../SuperMMSBros-ko-blast`). Run every command
  with absolute paths: the worktree is `W`, the main checkout (the folder on `main`) is `M`.
- **Already on `main` in the main checkout** (no feature branch): only do steps 2 and 7–8
  (commit, push, memory), and say so.
- If several worktrees have uncommitted work and it's unclear which feature is meant, ask.

## 2. Commit everything in the worktree

```bash
git -C "$W" status --short
```

- **Check before adding:** no symlinks (the worktree's `assets/music`, `fonts/ink_yugo.otf` and
  `sfx/menu_confirm.wav` links must stay ignored; if one shows up, don't commit it), no secrets,
  no scratch files. `.uid` and `.import` files of new assets and scripts do get committed.
- **Split the commits** (see "Mark shared changes" in `CLAUDE.md`):
  1. one `shared:` commit per shared change (anything outside the character's own files, e.g.
     `tools/sprites/body.py`, `tools/sprite_viewer/build.py`, `fighter/*.gd`, `match/match.gd`),
     message `shared: <what changed> for <why>`; generated files of *other* characters that changed
     only because a shared generator changed go in a `shared:` commit too;
  2. then the feature's own commit(s): `<Name>: <what the feature does>`.
- End every commit message with the attribution lines from the system reminder.

## 3. Merge `main` into the feature branch

```bash
git -C "$W" merge main
```

- **Conflicts:** two branches adding entries in the same spot (EXTRAS in `build.py`, lists, specs)
  → keep both. Real clashes in shared code → resolve by hand, keeping both features' behavior; ask
  the user if unclear.
- **Generated files are regenerated, never hand-merged:**
  `python3 -I tools/gen_fighter_sprites64.py super-mms-bros/assets/fighters` (all characters;
  afterwards `git status` should show no changes unless the merge needs them, which go in the
  merge commit). Sounds (`tools/gen_character_sfx.py <name> <downloads_dir>`) need the user's
  source files: if a sound conflicts, ask.
- Then import and run the **full** suite in the worktree; it must pass before going on:

```bash
godot --headless --path "$W/super-mms-bros" --import
godot --headless --path "$W/super-mms-bros" -s res://addons/gut/gut_cmdln.gd
```

## 4. List the shared commits

```bash
git -C "$W" log --oneline main..HEAD --grep '^shared:'
```

Tell the user each one in your reply (what changed and why).

## 5. Merge into `main` (in the main checkout)

- `M` must be on `main`. Uncommitted changes there are fine if they don't touch the merged files
  (usually only `.claude/memory/`); otherwise stop and ask.
- **The editor must not be open on `M`** (running `--import` alongside it can corrupt
  `.godot/uid_cache.bin`). If unsure, ask the user before importing.

```bash
git -C "$M" merge --no-edit <feature-branch>
godot --headless --path "$M/super-mms-bros" --import
godot --headless --path "$M/super-mms-bros" -s res://addons/gut/gut_cmdln.gd
```

All tests must pass in `M` too.

## 6. Push

```bash
git -C "$M" push origin main <feature-branch>
```

## 7. Remove the worktree

Only once the branch is merged and pushed and the worktree is clean:

```bash
git -C "$W" status --short            # must be empty
git -C "$M" branch --contains <feature-branch> | grep -q main
git -C "$M" worktree remove --force "$W"   # --force: ignored files (asset symlinks, .godot/)
git -C "$M" worktree list
ls "$M/super-mms-bros/assets/music"   # the real music is still there (only links were removed)
```

Keep the branch (character branches are long-lived; recreate the worktree from it as in
`CLAUDE.md` when needed).

## 8. Memory and report

- Update `.claude/memory/project-status.md` (and its line in `MEMORY.md`): what was merged, the
  test count, that the worktree is removed, what awaits a playtest. Commit
  (`Memory: <feature> merged to main`) and push.
- Reply with: the commits (shared ones called out), any conflicts and how they were resolved,
  the final test count, that `main` and the branch are pushed, and that the worktree is gone.
