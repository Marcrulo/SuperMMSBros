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
| 3 | 13.0–15.8 | logo | original logo + "MMS" sign slams on (tracked with OpenCV) | ✅ approved |
| 4 | 15.8–22.4 | gameplay montage | real captures, see below | 🔨 in progress |
| 5 | 22.4–33.4 | Smash Ball → Final Smashes (Mario Finale 22.4–27, Link Triforce 27–30.5, Kirby cook 30.5–33.4) | signature moves (ideas: Magnus Avatar State, Gitte, Mette potions) | todo |
| 6 | 33.4–37 | dark arena, a threat appears, veterans react | ominous beat | todo |
| 7 | 37–50 | NEWCOMER Meta Knight: red sky, airship, name card | **Mads** | todo |
| 8 | 50–65 | NEWCOMER Pit (65: Samus charge shot, white flash) | **Stig** (angel form) | todo |
| 9 | 65–75 | NEWCOMER Zero Suit Samus from smoke | **Sjippepigen** | todo |
| 10 | 75–84 | NEWCOMER Wario on motorcycle, crashes into group | **Pia** | todo |
| 11 | 84–94 | Wario close-up comedy → fart, everyone reacts | Pia close-up → belly flop | todo |
| 12 | 94–99.7 | mushroom cloud, white, logo (97–99.6), black | explosion, white, logo again (reuse scene 3's sign on the final logo) | todo |

Name cards in the reference: black band at the bottom, small "Newcomer" above a big serif name.

### Scene 4 plan (montage, 15.8–22.4)

| Time | Reference | Ours |
|------|-----------|------|
| 15.8–17.3 | wide 4-fighter fight | `4p_mms` capture (Casper, Kim, Henrik, Trine), slight push-in |
| 17.3–18.5 | castle establishing | `slot_sunset` plate, slow pan (no fighters) |
| 18.5–19.4 | big hit, close | `sunset_magnus_henrik` 7.6–8.5 s: Magnus on the ledge, Henrik KO blast at 8.2 s (blast bottom-centre) |
| 19.4–20.4 | two fighters trading | `cafe_trine_mette` ~37.2–38.2 s: KO burst at 37.7 s (bottom-left) |
| 20.4–21.2 | dark castle action | `lindevej_fidusen_gitte` ~33.0–33.8 s: Fidusen vs Gitte on the main platform, KO blast at 34 s top-left |
| 21.2–22.4 | Nintendog pops up in front of the camera | **Fidusen (monkey portrait) rises up close in front, tilting his head**, a blurred `4p_fc` fight behind |

Captures in `out/capture/` (50 s each, 30 fps, first ~4 s = countdown): `mms_casper_kim`,
`sunset_magnus_henrik`, `cafe_trine_mette`, `lindevej_fidusen_gitte`, `fc_nina_michael`,
and (4-player) `4p_mms`, `4p_fc` — re-record the 4p ones after the colour change.
`footage(img, name, t0, lt, view0=(cx, cy, zoom), view1=..., dur=...)` crops/zooms them
(zoom 2 = pixels doubled, stays crisp).

## Decisions and feedback so far

- User: "It doesn't all have to be gameplay footage" — mix hand-built shots and captures.
- Portrait close-ups (the cutouts in `assets/fighters/portraits/cutouts/`) for hero shots; sprites
  scaled by whole numbers, nearest-neighbour, for action.
- Sprite strips aren't always square: drawings per strip come from `fighter_visuals.gd` ANIMATIONS
  (mirrored in `common.DRAWINGS` / `TICKS`).
- The audio is Nintendo's music: fine for the user's own use; YouTube would likely flag it.
- The user can't be shown frames by Claude directly — report file paths
  (`tools/trailer/out/<scene>.mp4` and `_compare.mp4`) and ask how it looks.
- Finally: concatenate all scene mp4s in order (ffmpeg concat) into `out/trailer.mp4`.
