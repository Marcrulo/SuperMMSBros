"""Builds the sprite viewer page: tools/sprite_viewer/template.html with every character's strips
embedded (as data: URIs), so the page works on its own anywhere, e.g. published as an artifact.
Usage: python3 -I tools/sprite_viewer/build.py <strips_dir> <out.html> [previews_dir]
  e.g. python3 -I tools/sprite_viewer/build.py super-mms-bros/assets/fighters viewer.html
"""
import base64
import json
import sys
from pathlib import Path

from PIL import Image

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
import fighter64_looks as looks  # noqa: E402

# Ticks per drawing and looping, as in fighter/fighter_visuals.gd; strike = the drawings shown on
# a move's active frames (docs/specs/art-guide.md, the bold numbers), 0-based.
ANIMS = {
    "idle": ([8, 8, 8, 8], True), "run": ([5] * 6, True), "crouch": ([2, 2], False),
    "jump": ([4, 4], False), "fall": ([6, 6], True), "helpless": ([6, 6], True),
    "shield": ([1], False), "dizzy": ([10, 10], True), "hurt": ([4, 4], True),
    "spot_dodge": ([3, 12, 5], False), "roll": ([6] * 4, False), "air_dodge": ([4, 4], False),
    "ledge": ([12, 12], True), "ledge_climb": ([6, 7, 7], False),
    "jab": ([2, 2, 3, 4, 3], False), "down_tilt": ([3, 2, 3, 4, 3], False),
    "up_tilt": ([3, 2, 4, 4, 4], False), "side_tilt": ([4, 3, 3, 5, 5], False),
    "neutral_air": ([2, 1, 6, 3, 3], False), "forward_air": ([3, 2, 3, 4, 3], False),
    "back_air": ([3, 3, 3, 4, 4], False), "up_air": ([2, 2, 4, 4, 3], False),
    "down_air": ([3, 3, 3, 4, 4], False), "neutral_special_charge": ([6, 6], True),
    "neutral_special": ([3, 4, 5, 5], False), "down_special_dive": ([1], False),
    "down_special": ([5, 5, 6, 6, 6], False), "side_special": ([5, 5, 6, 6], False),
    "up_special": ([4, 12, 1], False),
}
STRIKE = {"jab": [2], "down_tilt": [2], "up_tilt": [2], "side_tilt": [2], "neutral_air": [2],
          "forward_air": [2], "back_air": [2], "up_air": [2], "down_air": [2],
          "neutral_special": [1], "down_special": [2], "up_special": [1]}
# Pictures a character has besides its strips, shown as extra tiles: file, ticks per drawing, loop.
EXTRAS = {
    "fighter_pounce.png": ("pounce", [8, 22, 10, 6, 8], False,
                           "Fidusen's side special: crouch, leap (aimed at the opponent ahead), cling (the caught fighter is held), strike on cling frame 10, kick off backward."),
    "rope_preview_short.png": ("ropes (short)", [1] * 30, True,
                               "Preview at game scale: the game draws her ropes itself. Short ropes: one turn (30 ticks), 3 % a hit; only the tips hurt."),
    "rope_preview_long.png": ("ropes (long)", [1] * 48, True,
                              "Preview at game scale: long ropes, one turn (48 ticks), 2 % a hit. Down special switches short ↔ long."),
    "rope_preview_charge.png": ("frenzy charge", [1] * 64, False,
                                "Preview at game scale: holding B. The ring above her head fills over 1 s (dim until 20 ticks: let go earlier and nothing happens), flashing when full; her ropes light up as it fills."),
    "frenzy_meter_preview.png": ("frenzy meter", [6] * 48 + [1] * 16, False,
                                 "Mock-up of her player card (no text): the frenzy meter refills over 12 s (sped up here), then flashes when full: B can be charged only then."),
    "rope_preview_frenzy.png": ("ropes (frenzy)", [1] * 15, True,
                                "Preview at game scale: her charged neutral special: for 2 seconds the ropes spin twice as fast, lit up; their hits deal no damage but knock back hard."),
    "painting_preview.png": ("painting smash", [1] * 55, False,
                             "Preview at game scale: her neutral special. A short charge, then the swing lands on its first active frame: the painting breaks (canvas torn, frame snapped) and the shards burst out. A miss or a shield leaves it whole."),
    "avatar_preview.png": ("Avatar State", [1] * 120, True,
                           "Real game frames: Magnus's Avatar State. 1 s frozen (the rise) while water, fire, air and earth appear one by one, eyes glowing, then the flight with the elements swirling round him."),
    "cry.png": ("crying drawings", [4, 4, 4, 4], True,
                "His cry.png strip: the lip wobbling, two wails (swapped every 4 ticks while the tears come), a sniffle. Eyes shut tight behind his glasses, tears down both cheeks."),
    "angry.png": ("angry drawings", [5, 5, 6, 6, 6, 12], False,
                  "His angry.png strip: the 5 down special drawings, then the dive, with the angry red face."),
    "cry_preview.png": ("crying (B)", [1] * 48, True,
                        "Real game frames: his neutral special. He bursts into tears: 6 pairs, each pair one tear arcing forward and one backward, landing about 80 px out on both sides. 1.5 % a tear."),
    "fireball_preview.png": ("aimed fireball (Side+B)", [1] * 44, True,
                             "Real game frames: his side special from the air. The fireball flies straight at the head of the nearest foe in front of him within 390 px (else straight ahead)."),
    "fart_preview.png": ("fart burst (Up+B)", [1] * 56, True,
                         "Real game frames: his up special. The fart launches him; the cloud hangs where he took off for 45 ticks, swelling and fading (a look only: the burst around him is the hit)."),
    "angry_preview.png": ("angry earth smash (Down+B)", [1] * 28, True,
                          "Real game frames: his down special. Red in the face, brows down, teeth gritted, an anger mark; rocks jut out of the floor on both sides during the burst."),
    "badge_preview.png": ("element badge", [20] * 5 + [6] * 8, True,
                          "Mock-up of his player card (no text): water, fire, air, earth light up as each lands a hit; with all four they flash (Avatar State)."),
    "fighter_down_special_left.png": ("down special (facing left)", [5, 5, 6, 6, 6], False,
                                      "Drawn for facing left so the stop sign's lettering isn't mirrored."),
    "select_pose_preview.png": ("signature move (character select)", [2] * 50, True,
                                "Real frames of P1's panel on the character select, every 2 ticks: what the character does when locked in (made by select_pose_capture.gd), then back to idle."),
    "angel.png": ("angel drawings (Up+B)", [4] * 8, True,
                  "Stig's angel.png strip: four eye-covered bands interlocking like a gyroscope in a ring of flame, the bands sliding round (8 drawings, 4 ticks each). Drawn at 3/4 in the game (96 px across, twice his height)."),
    "angel_preview.png": ("angel form (Up+B)", [2] * 46, False,
                          "Real game frames (every 2nd tick): his up special. 8 ticks transforming (growing in with a flash), then 60 ticks flying wherever he holds (here up, right, down-left, hover), then back to Stig with a puff, helpless."),
    "holy_fire_preview.png": ("holy fire (Side+B)", [1] * 72, False,
                              "Real game frames: his side special. He prays (halo glowing) and the orb of light flies while K is held: straight, then steered up, then let go: it explodes, stronger the longer it flew."),
    "fighter_pray.png": ("praying", [8, 14, 14], True,
                         "Stig's own strip for his signature move on the character select: hands coming together, then folded at his chest (head bowed), breathing."),
    "fighter_eat.png": ("eating a banana", [10, 10, 12, 20], True,
                        "Fidusen's own strip for his signature move on the character select: a peeled banana, a bite, chewing, the empty peel."),
    "fighter_puff.png": ("puffed up (air jump)", [4, 18, 6], False,
                         "Shown on every air jump: inflating (4 ticks), round while she rises, deflating (6 ticks) once she falls."),
    "fighter_banner.png": ("Leverkusen banner (Up+B)", [8, 8, 8, 10], True,
                           "Pia's up special: raising it, held high (the cloth waves: the two middle drawings alternate every 8 ticks for 1.5 s), lowering it. Everyone within 100 px is dizzy while it's up."),
    "fighter_banner_left.png": ("banner (facing left)", [8, 8, 8, 10], True,
                                "Drawn for facing left so \"B04\" isn't mirrored."),
    "pia_banner_preview.png": ("banner with its range", [2] * 54, True,
                               "Preview at game scale, every 2 ticks: the faint red ring the game draws while the banner is up shows its 100 px range."),
    "fighter_coffee_splash.png": ("coffee splash (Up+B)", [8, 3, 7, 10], False,
                                  "Trine's up special: the mug low at her hip, flung straight up (coffee leaving it), upside down, then the arm comes down. No lift: it's an anti-air hit, not a recovery."),
    "fighter_camera_flash.png": ("camera flash (Down+B)", [6, 6, 4, 12, 8], False,
                                 "Michael's down special: bending forward, his phone held down low in front of his feet pointing up, the flash (lit white), still aiming, straightening up."),
    "michael_flash_preview.png": ("camera flash with the flash", [1] * 36, True,
                                  "Preview at game scale, every tick: the starburst and the cone of light the game draws from his phone on the flash, shooting up and fading over 8 ticks. The cone reaches the top of the hitbox."),
    "fighter_sun.png": ("little sun (Up+B)", [5, 5, 40, 14], False,
                        "Michael's up special: raising both hands, held just above his head, squinting under the sun (while it's out, 40 ticks), lowering them. No lift: the game draws the sun over his head."),
    "michael_sun_preview.png": ("little sun with its heat", [1] * 66, True,
                                "Real game frames, every tick: the sun grows over his head, a faint orange glow shows the heat aura; Casper standing close is burnt (2 %) every 12 ticks."),
    "michael_sunburn_preview.png": ("sunburn", [30] * 4, True,
                                    "Real game frames: Michael after 0, 1, 2 and 3 suns. Each one shifts only his skin a step redder; the third is fully burnt (very red). A new stock clears it."),
    "baby_hit_preview.png": ("baby launch (Up+B), hit", [1] * 50, True,
                             "Real game frames: her up special. The launch sends her up and the baby falls out under her onto the foe below: 8 %, launched down and away."),
    "baby_floor_preview.png": ("baby launch (Up+B), on the floor", [1] * 60, True,
                               "Real game frames: a baby that misses lands, lies crying for half a second (harmless) and fades."),
    "trine_splash_preview.png": ("coffee splash with the splash", [1] * 28, True,
                                 "Preview at game scale, every tick: the coffee burst the game draws over her head while the hit is out, then the droplets falling and fading."),
    "fighter_grab_throw.png": ("throw", [3, 5, 6, 4, 12, 10], False,
                               "Mads's command-grab throw (the victim is drawn by the game, in his hands). He turns round on drawing 4."),
    "hand.png": ("summoned hand", [60, 13], True,
                 "Hovers (open) for 60 ticks, then slams (flat). The game adds the shadow and bob."),
    "projectile.png": ("projectile", [4, 4, 4], True, "Spins while flying."),
    "speaker.png": ("speaker", [30, 30], True,
                    "Henrik's loudspeaker: at rest, and on the beat (cone pushed out). The game turns its side panel toward him."),
    "speaker_jam_preview.png": ("speaker jam (down special)", [1] * 96, True,
                                "Preview at game scale, every tick: Henrik swings the guitar round (12), a speaker pops up on each side and he plays for 72 ticks; on 4 beats each speaker blasts (3 %) whoever is next to it away to the side; then he lowers the guitar (12) as they sink."),
    "susanne.png": ("Susanne", [10, 5, 4, 12], False,
                    "Henrik's secretary, summoned by his side special: floating ready (while she glides), the windup, the uppercut, after. The game adds a violet aura and fades her in and out."),
    "susanne_tap_preview.png": ("Susanne: tap (Side+B)", [1] * 44, True,
                                "Real game frames, every tick: a tap. Henrik points, Susanne appears in front of him, glides 32 px forward and uppercuts (8 %), launching up."),
    "susanne_charged_preview.png": ("Susanne: full charge (Side+B)", [1] * 88, True,
                                    "Real game frames, every tick: B held. A glow grows on his fingertip for 45 ticks; then she glides 112 px forward and uppercuts hard (16 %)."),
    "moustache_catch_preview.png": ("moustache lasso: catch (Up+B)", [1] * 40, True,
                                    "Real game frames, every tick: Henrik's up special (Sjippepigen's lasso). His moustache shoots out as two hairy strands, catches the foe in reach, reels them in over 12 ticks and whips them away (7 %); he pops up."),
    "moustache_ledge_preview.png": ("moustache lasso: ledge", [1] * 30, True,
                                    "Real game frames, every tick: with a free ledge in reach the moustache catches its corner and pulls him up to hang from it over 12 ticks."),
    "moustache_miss_preview.png": ("moustache lasso: miss", [1] * 30, True,
                                   "Real game frames, every tick: nothing in reach: the moustache shoots out 100 px at 45° and back over 18 ticks while he falls."),
    "peel.png": ("banana peel", [60], True, "Lies on the floor until someone slips on it."),
    "mette_smash_red_preview.png": ("flask smash, red (B)", [1] * 48, False,
                                    "Mette's neutral special with red: smashes the flask in front of her on frame 9. 12 %, light knockback. Every tick."),
    "mette_smash_blue_preview.png": ("flask smash, blue (B)", [1] * 48, False,
                                     "With blue: 4 %, strong knockback that grows fast with %. Every tick."),
    "mette_smash_green_preview.png": ("flask smash, green (B)", [1] * 48, False,
                                      "With green: 4 %, barely moves them, then they're dizzy for 1 s. Every tick."),
    "gitte_glow_preview.png": ("hand glow (+ red, − blue, ÷ orange, × green)", [10] * 101, True,
                               "Every drawing of every animation in order, with the glow the game draws on both fists: red in + (harder knockback), blue in − (the magnet tug), orange in ÷ (small and fast), green in × (big, stronger specials), cycling per animation here. The halo pulses gently. The back fist's glow shows even where that hand is behind her body."),
    "gitte_popup_preview.png": ("stance pop-up", [3] * 60, True,
                                "Preview at game scale: the icon that pops up over her head for 45 ticks (0.75 s) when she switches stance: + red, − blue, ÷ orange (drawn small), × green (drawn big). It pops in with an overshoot, drifts up and fades out."),
    "mette_jump_red_preview.png": ("flask jump, red: blast (Up+B)", [2] * 38, True,
                                   "Real game frames, every 2 ticks: her up special with red. The flask detonates at her feet (9 %, hitting Casper next to her) and blasts her up the highest; then helpless."),
    "mette_jump_green_preview.png": ("flask jump, green: bounce (Up+B)", [2] * 38, True,
                                     "Real game frames, every 2 ticks: her up special with green. A rubber ball appears below her feet and bounces her up; Casper touching it is pushed away from its center (3 %). It lasts 24 ticks."),
    "mette_jump_blue_preview.png": ("flask jump, blue: float (Up+B)", [2] * 58, True,
                                    "Real game frames, every 2 ticks: her up special with blue. Steam and bubbles carry her up slowly (70 px/s for 1.5 s) and she can steer wider; no hit. Then helpless."),
    "mette_flask_preview.png": ("flask in hand (every drawing)", [10] * 105, True,
                                "Every drawing of every animation in order (the last four: idle facing left), with the flask the game draws in her front hand. She always holds her current potion; the colours cycle here just to show all three."),
    "mette_switch_preview.png": ("pick a potion (down special)", [1] * 56, False,
                                 "Mette's down special three times, a real game frame every tick: red → blue → green → red. The flask in her hand shows only the new potion."),
    "mette_throw_preview.png": ("flask throw (side special)", [2] * 24, False,
                                "Mette's side special, every 2 ticks: the flask leaves her hand on frame 10, spins in an arc and leaves a puddle where it lands."),
    "mette_puddles_preview.png": ("puddles", [2] * 36, True,
                                  "Red acid (1 % every 15 ticks), blue ice (slippery), green glue (slow, low jumps). Each lasts 8 s, at most 2 of hers."),
    "mette_steam_preview.png": ("steam (red + blue)", [2] * 24, False,
                                "Blue lands on a red puddle: a steam column blows everyone in it upward (3 %). Every 2 ticks."),
    "mette_explosion_preview.png": ("explosion (red + green)", [1] * 28, False,
                                    "Green lands on a red puddle: it explodes (14 %, strong knockback, Mette too). Every tick."),
    "mette_foam_preview.png": ("foam pillar (blue + green)", [2] * 37, False,
                               "Green lands on a blue puddle: elephant toothpaste. The pillar rises in 12 ticks, popping up whoever stands there; its top is a platform for 5 s."),
    "kim_jab_preview.png": ("hammer blow (A)", [1] * 15, False,
                            "Kim's jab, a real game frame every tick (the game draws the hammer in his fist, turning with his arm): raised, cocked behind his head, swung down in front. 4 / 3 / 7 frames, 4 %."),
    "kim_axe_preview.png": ("axe chop (side A)", [1] * 31, False,
                            "Kim's side tilt: lifted and cocked high behind his head for 12 frames, chopped down in front on 4, 14 to recover. Slow, 14 %, 43 px of reach."),
    "kim_axe_air_preview.png": ("axe chop in the air (side A in the air)", [1] * 31, False,
                                "Kim's forward air: the same chop in the air (12 / 4 / 14, 14 %). Like any aerial it ends when he lands, here partway through the recovery."),
    "kim_screwdriver_preview.png": ("screwdriver stab (down A)", [1] * 18, False,
                                    "Kim's down tilt: the screwdriver in his fist, stabbed low along the floor. 5 %, pops up."),
    "kim_hammer_preview.png": ("hammer (neutral special)", [2] * 23, False,
                               "Kim's throw: a real game frame every 2 ticks (the game draws the hammer itself). Thrown on frame 10, spins while it flies, gone when it lands."),
    "kim_ladder_preview.png": ("ladder (up special)", [2] * 27, False,
                               "Kim's up special: the ladder goes up on frame 6, he climbs it for 16 ticks, then jumps off. Every 2 ticks, from a real game frame."),
    "kim_blower_preview.png": ("leaf blower (down special)", [2] * 27, False,
                               "Kim's down special: winds up for 20 ticks, then the gust (white lines) pushes the other fighter away for no damage."),
    "kim_torch_preview.png": ("torch (side special)", [2] * 30, False,
                              "Kim's side special: a small flamethrower for 40 ticks that hits again every 8 ticks."),
    "kim_burn_preview.png": ("torch + burning", [3] * 87, False,
                             "Real game frames every 3 ticks: Kim torches Pia (2 % every 8 ticks); once the flame stops hitting her she burns for 3 s, 1 % every 30 ticks (6 % in all), no knockback. Doesn't stack: catching fire again restarts the 3 s."),
    "nina_song_preview.png": ("lullaby (down special)", [2] * 75, False,
                              "Nina's down special, a real game frame every 2 ticks: a breath in (20 ticks), then she sings for 1 s while notes float out to the song's reach; Casper falls asleep for 2 s (dizzy, with z's), shield or not."),
    "burst.png": ("light burst", [3, 3, 3, 3], False,
                  "Cross smash: drawn on the floor from where the cross hits, from the first active frame."),
    "dust.png": ("flop dust", [3, 3, 3, 3], False,
                 "Belly flop: drawn on the floor on both sides of her (mirrored), from the landing tick."),
    "pyramid.png": ("pyramid", [60], True,
                    "Rises out of the floor under her (only the part above the floor shows), then sinks back."),
}
NOTES = {
    "side_special": "The projectile appears at the start of drawing 3 (the game draws it).",
    "neutral_special_charge": "The game adds a growing glow on the fists while charging.",
    "shield": "The game draws the shield bubble around the body.",
    "up_special": "Drawing 3 is held while rising.",
    "down_special_dive": "Held for the whole dive.",
    "ledge": "Hanging from the ledge, which is to the right.",
}


def main(strips_dir, out, previews_dir=None):
    strips_dir = Path(strips_dir)
    data = {"characters": [], "anims": {}, "strips": {}, "extras": {}, "view": [64, 64]}
    for name, (ticks, loop) in ANIMS.items():
        data["anims"][name] = {"ticks": ticks, "loop": loop, "strike": STRIKE.get(name, []),
                               "note": NOTES.get(name, "")}
    for cid, c in looks.CHARACTERS.items():
        data["characters"].append({"id": cid, "name": c["name"]})
        data["strips"][cid] = {}
        for name, (ticks, _) in ANIMS.items():
            path = strips_dir / cid / f"fighter_{name}.png"
            png = path.read_bytes()
            data["strips"][cid][name] = "data:image/png;base64," + base64.b64encode(png).decode()
            with Image.open(path) as img:
                # The view fits the biggest frame (a character with a weapon has a bigger canvas).
                data["view"] = [max(data["view"][0], img.width // len(ticks)),
                                max(data["view"][1], img.height)]
        for file, (title, ticks, loop, note) in EXTRAS.items():
            path = strips_dir / cid / file
            if not path.exists() and previews_dir:
                path = Path(previews_dir) / cid / file
            if path.exists():
                data["extras"].setdefault(cid, {})[title] = {
                    "src": "data:image/png;base64," + base64.b64encode(path.read_bytes()).decode(),
                    "ticks": ticks, "loop": loop, "strike": [], "note": note}
    html = (HERE / "template.html").read_text().replace("/*DATA*/null", json.dumps(data))
    Path(out).write_text(html)
    print(f"{out}: {len(html) / 1e6:.1f} MB")


if __name__ == "__main__":
    # Optional 3rd argument: a folder of preview pictures (made by rope_strips.py) not in the game.
    main(sys.argv[1], sys.argv[2], sys.argv[3] if len(sys.argv) > 3 else None)
