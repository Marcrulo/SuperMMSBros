# Super MMS Bros trailer

A ~1:40 trailer cut shot-for-shot to the **Super Smash Bros. Brawl E3 trailer**, keeping its audio
(0:00–1:39.7, ending on the logo) and replacing the visuals with our characters. Built **one scene
at a time**; the user reviews each scene before the next, then everything is joined into one video.

Reference video (not in the repo):
`~/Downloads/youtube/Super Smash Bros. Brawl Nintendo Wii Trailer - E3 Trailer [PbetJKOQB7k].mp4`
(1920×1080, 30 fps). The audio of each rendered scene is the matching slice of this file.

## How it works

- `common.py` — shared helpers: sprite loading (`anim`, `move_frame` with the game's tick timings),
  portraits, stage plates + `StageCam` (world coords → screen), `hero()` close-up with the golden
  ring, `footage()` (crop/zoom into a game capture), `render()` / `stills()`.
- `scene_NN_<name>.py` — one per scene: `START`, `END` (seconds in the reference) and
  `draw(t, img)` (t = seconds from the scene start, img = 1920×1080 RGBA).
- `ref_frames.py` — decode frames of any video (reference or capture); OpenCV logo tracking;
  painting out the IGN watermark.
- `godot/plates.gd` — renders every stage empty to `out/plates/<id>_back.png` (backdrop + platform
  backs) and `<id>_front.png` (platform front lip only), 1920×1080 = game world ×4. Sprites go
  between the two layers. One sprite pixel = 3 plate pixels. Main platform top = world y 192.
- `out/` (git-ignored) — renders, stills, plates, captures.

```bash
cd tools/trailer
python3 -c "import common, scene_02_heroes as s; common.stills(s, [0.5, 1.0, 2.0])"  # quick look
python3 -c "import common, scene_02_heroes as s; common.render(s)"   # out/<scene>.mp4 + _compare.mp4
# stage plates (needs a window, not --headless):
godot --path super-mms-bros -s "$PWD/tools/trailer/godot/plates.gd" -- --out="$PWD/tools/trailer/out/plates"
```

`render()` also writes `<scene>_compare.mp4`: ours beside the reference, for timing checks.

### Game footage (Godot Movie Maker)

```bash
# temporarily force 1080p (window_width_override is 1440 in project.godot) — DELETE afterwards
printf '[display]\n\nwindow/size/window_width_override=1920\nwindow/size/window_height_override=1080\n' > super-mms-bros/override.cfg
godot --path super-mms-bros --write-movie "$PWD/tools/trailer/out/capture/NAME.avi" --fixed-fps 30 \
  --quit-after 1500 -- --p1=cpu --stage=mms --char=casper --p2char=kim
rm super-mms-bros/override.cfg
```

Stage ids: `mms`, `fc`, `slot_sunset`, `cafe_station`, `lindevej`, `cafe_slotsbio`.

**4-fighter matches** come from a throwaway branch/worktree, `trailer-4p` at
`../SuperMMSBros-trailer4p` (never merge it into main). Uncommitted changes there: P3/P4 fighter
nodes + spawn points (x 122 / 358), `--p3char=` / `--p4char=`, P3/P4 always CPU, each CPU targets
its nearest opponent, HUD lays out N cards, player colours red/blue/green/yellow (Sweetie 16:
`#b13e53 #3b5dc9 #38b764 #ffcd75`), no duplicate picks (a taken character gives way to the next
free one). Record with `--p1=cpu --p2=cpu --char=.. --p2char=.. --p3char=.. --p4char=..` from that
worktree (with its own override.cfg). Delete the worktree + branch when the trailer is done.

## Casting (chosen by the user)

- Veterans (the opening four, Mario/Link/Pikachu/Kirby roles): **Casper, Michael, Nina, Gitte**.
- Newcomer reveals, in order: **Mads** (Meta Knight role, red sky/airship), **Stig** (Pit role,
  angel form with wings), **Sjippepigen** (Zero Suit Samus role, steps out of smoke),
  **Pia** (Wario role, rides in; the finale gag — her belly flop replaces Wario's fart).
- Keep the four newcomers out of earlier scenes so their reveals stay fresh.
- Everyone else (Kim, Henrik, Trine, Mette, Magnus, Fidusen) appears in the montage / group shots.
- Logo: the **original Brawl logo** lifted from the reference frames, with a wooden sign painted
  "MMS" (red, dripping) slammed over "SMASH" (user's idea; "Brawl" stays visible).

## Scenes (times = seconds in the reference)

| # | Time | Reference | Ours | Status |
|---|------|-----------|------|--------|
| 1 | 0–6.17 | veterans run in on black, Mario close-up + light ring | Casper/Michael/Nina/Gitte run in (big sprites), Casper portrait + ring | ✅ approved |
| 2 | 6.17–13.0 | hero close-ups (ring → stage), group on stage, white flash | each veteran's portrait, ring → their stage (MMS, FC, Castle sunset, Cafe Station); four on MMS swinging; flash | ✅ approved |
| 3 | 13.0–15.8 | logo | original logo + "MMS" sign slams on (tracked with OpenCV), with a smack (game's `hit_heavy` + `land`, `SFX`) | ✅ approved |
| 4 | 15.8–22.4 | gameplay montage | captures + hand-built shots, see below | ✅ approved |
| 5 | 22.4–33.4 | Smash Ball → Final Smashes (Mario Finale 22.4–27, Link Triforce 27–30.5, Kirby cook 30.5–33.4) | glowing orb; Casper's giant fire streams, Michael's giant hands (rain down fingers-first on Casper + Nina, then one huge slap), Gitte's pyramid — see below | ✅ approved |
| 6 | 33.4–36.77 | dark arena, the Halberd looms, veterans look up (Link draws his sword) | **giant shadow of Mads** (user's pick) rises behind dark MMS, glasses glint; low angle: veterans under his huge head, Michael sends a giant hand up — `scene_06_shadow.py` | ✅ approved |
| 7 | 36.77–48.87 | NEWCOMER Meta Knight: airship, rises over the deck, name card (top band), gameplay, cape spin | **Mads**: his giant shadow drifts over red-sky MMS; he climbs onto the top platform, glasses glint, lollipop out, card "Nykommer MADS"; leaps away; capture `4p_mms_mads2`, three cuts where Mads lands hits (picked from the game's hit log), red-graded; red sky + a twinkle that's an orb of light shot down at him; close: he dodges (see-through), wide: it bursts on the deck — `scene_07_mads.py` | ✅ rendered (no review) |
| 8 | 48.87–65.7 | NEWCOMER Pit glides in, bow, card (bottom band), MK dash, blades, fight; Samus charge shot → white | **Stig**: angel form descends → flash → Stig praying close, loosing orbs of holy light like Pit's arrows (also under the card); Mads runs along the deck, jumps an orb skimming at him, flies at the camera; Stig draws his cross; capture `stig_mads`; Michael's little sun grows huge (the charge shot), Mads/Stig portraits, the sun fires → white — `scene_08_stig.py` | ✅ rendered (no review) |
| 9 | 65.7–75.37 | NEWCOMER Zero Suit Samus walks out of smoke, aims, card (bottom), face-off with Pit, motorbike wheel close, they turn | **Sjippepigen** (the skipping-girl statue) skips out of smoke on dim Cafe Slotsbio with her jump rope (`with_rope()`, the game's rope shape), rises and skips faster, portrait + card; face-off with Stig; Pia's cargo bike wheel rolls past the lens (`common.bike`); they turn — `scene_09_sjippepigen.py` | ✅ rendered (no review) |
| 10 | 75.37–83.87 | NEWCOMER Wario rides in on his motorbike, card (bottom), jumps, crashes into Pit + ZSS | **Pia** on her cargo bike (`rider()` = `common.bike` + her crouch drawing) along a dirt road by the castle lake; pedal/wheel close-ups; portrait + card; wheelie jump; crashes into Stig + Sjippepigen on the sunset stage — `scene_10_pia.py` | ✅ rendered (no review) |
| 11 | 83.87–94.04 | Wario close-up comedy → fart, everyone reacts | group stares; Pia close (looks around, grins, her bike wrecked behind); her belly swells up like Wario's (`inflate()` warp) and she stays round for the leap; group worried; she leaps and belly-flops → flash; wall of shocked portraits in uneven slanted panels (like the reference); horizon glow — `scene_11_belly_flop.py` | ✅ rendered (no review) |
| 12 | 94.04–99.7 | mushroom cloud, white, logo (96.9–99.67), black | night castle, glowing mushroom cloud; white; the reference's final logo with scene 3's sign tracked on (key frame matched to scene 3's) — `scene_12_finale.py` | ✅ rendered (no review) |

Name cards in the reference: black band at the bottom, small "Newcomer" above a big serif name.

### Scene 4 (montage, 15.8–22.4) — `scene_04_montage.py`

Reference cuts (scene s): 1.5, 2.73, 3.65, 4.5, 5.45.

| Scene s | Reference | Ours |
|------|-----------|------|
| 0–1.5 | wide 4-fighter fight | `4p_mms` 11.6 s (Casper, Kim, Henrik, Trine), push-in 1.3→1.7 (HUD cropped out) |
| 1.5–2.73 | castle establishing | `slot_sunset` backdrop art, slow pan; Kim launched over the castle with a puff trail |
| 2.73–3.65 | big hit, close | `sunset_magnus_henrik` 7.6 s: Henrik's KO blast on Magnus |
| 3.65–4.5 | two fighters trading | **hand-built** on the Cafe Station plate: Trine's tilt hits Mette, Mette's kick launches Trine (sparks, shake) — the capture had no real exchange |
| 4.5–5.45 | dark castle action | `lindevej_fidusen_gitte` 33.4 s, graded dark/cold + vignette: Gitte's chainsaw sends Fidusen flying (spark at the hit) |
| 5.45–6.6 | Nintendog pops up | Fidusen's portrait (×5) pops up close, tilts his head; blurred `4p_fc` 6.0 s behind (Nina, Michael, Magnus, Mette) |

### Scene 5 (Final Smashes, 22.4–33.4) — `scene_05_final_smash.py`

Picked by the user: Casper = giant fire streams (Mario Finale), Michael = giant hands (Triforce
Slash), Gitte = pyramid (Kirby cook). Casper is the victim of the last two, like Mario.
Reference cuts (scene s): 0.87, 1.67, 2.4, 4.63, 5.63, 8.07, 9.0.

| Scene s | Ours |
|------|------|
| 0–0.87 | our own glowing orb (rainbow sphere, white four-pointed star — not the Smash emblem) bobbing on MMS; Casper jumps and up-airs it; burst to white |
| 0.87–1.67 | Casper portrait in the fire aura (`common.aura`), glowing eyes, red-graded MMS behind |
| 1.67–2.4 | Casper charging, fire sparks drawn into his hands |
| 2.4–4.63 | two wavy fire streams sweep right; Nina, Michael, Gitte blown away |
| 4.63–5.63 | Michael portrait rises in, aura, on black |
| 5.63–8.07 | starfield: giant hands (`slot_05/hand.png`) clap Casper 4×, then one slams him down (flash) |
| 8.07–9.0 | Gitte portrait push-in, aura, glowing eyes |
| 9.0–11.0 | red Cafe Station: Gitte (aura) raises the pyramid (`slot_02/pyramid.png`); only Casper's head pokes out of the top |

Note: Casper's real side-special projectile is a small blue orb; the streams are fire as picked.

Captures in `out/capture/` (50 s each, 30 fps, first ~4 s = countdown): `mms_casper_kim`,
`sunset_magnus_henrik`, `cafe_trine_mette`, `lindevej_fidusen_gitte`, `fc_nina_michael`,
and (4-player, re-recorded with the red/blue/green/yellow colours) `4p_mms` (Casper, Kim, Henrik, Trine), `4p_fc` (Nina, Michael, Magnus, Mette).
`footage(img, name, t0, lt, view0=(cx, cy, zoom), view1=..., dur=...)` crops/zooms them
(zoom 2 = pixels doubled, stays crisp).

## Decisions and feedback so far

- **From scene 7 on (2026-12-17) Claude works alone**: no waiting for approvals — render each scene,
  check its stills, move on; at the end join everything into `out/trailer.mp4`, then commit
  `tools/trailer/` on main and push. Keep context lean: small contact sheets, few image reads,
  update this table after every scene so a fresh session can continue.
- Name cards: **"Nykommer"** (Danish) above the name as shown on the character select
  (Mads, Stig, Sjippepigen, Pia).
- Pia rides in on a **bicycle** (scene 10), pedalling furiously, then crashes into the group.

- User: "It doesn't all have to be gameplay footage" — mix hand-built shots and captures.
- Portrait close-ups (the cutouts in `assets/fighters/portraits/cutouts/`) for hero shots; sprites
  scaled by whole numbers, nearest-neighbour, for action.
- Sprite strips aren't always square: drawings per strip come from `fighter_visuals.gd` ANIMATIONS
  (mirrored in `common.DRAWINGS` / `TICKS`).
- The audio is Nintendo's music: fine for the user's own use; YouTube would likely flag it.
- The user can't be shown frames by Claude directly — report file paths
  (`tools/trailer/out/<scene>.mp4` and `_compare.mp4`) and ask how it looks.
- **Done 2026-12-17: `out/trailer.mp4`** (99.7 s, 2991 frames). Re-join after changing a scene:
  `common.render(scene)` for it, then `python3 join.py` → `out/trailer.mp4` and
  `out/trailer_compare.mp4` (ours | the reference). The video is concatenated, the reference audio
  laid over the whole with every scene's `SFX` mixed in (no seams). `render()` counts
  frames on the absolute 30 fps grid, so scenes join without drift.
- Name cards sit on a **frozen frame** (as in the reference), in every reveal.
- Footage of a character *winning*: the throwaway `trailer-4p` worktree prints `HIT <s> <attacker> -> <victim>`
  (character ids, s = movie seconds) for every hit; record with `| grep ^HIT` and pick windows from it.
- Scenes 7–12 were made without per-scene review (user's instruction); the user reviews the whole.
- The `trailer-4p` worktree/branch is still there (kept in case footage needs re-recording) —
  delete it (`git worktree remove ../SuperMMSBros-trailer4p && git branch -D trailer-4p`) once the
  user is happy with the trailer.
