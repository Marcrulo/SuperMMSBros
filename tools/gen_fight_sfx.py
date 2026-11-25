"""Builds the fight sound effects (docs/specs/sound.md) from free CC0 packs on OpenGameArt.

Downloads each pack into <downloads_dir>/<pack>/ (once), unpacks it there, cuts and fades the
chosen file where needed, and prepares it with prepare_music.prepare_sfx (silence trimmed,
loudness-normalized, 16-bit 44.1 kHz WAV) into <out_dir>/<name>.wav. Then rewrites the fight
section of <out_dir>/../CREDITS.txt. Deterministic for the same packs.
Some sounds (MIXES) are several files layered and compressed into one.
Usage: python3 -I tools/gen_fight_sfx.py <downloads_dir> super-mms-bros/assets/sfx/fight [name...]
(with names: only those sounds; the credits are rewritten in full either way)
Needs curl, 7z, unzip and ffmpeg.
"""
import subprocess
import sys
import tempfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from prepare_music import prepare_sfx  # noqa: E402

FILES = "https://opengameart.org/sites/default/files/"
PAGE = "https://opengameart.org/content/"
# pack: (archive file on OpenGameArt, page, title, author). All CC0.
PACKS = {
    "hits": ("independent_nu_ljudbank-hits_and_punches.7z", "37-hitspunches", "37 hits/punches",
             "qubodup"),
    "blocks": ("impact_-_starninjas.zip", "10-impactshield-blocks", "10 Impact/Shield Blocks",
               "StarNinjas"),
    "breaking": ("sfx_breaking_and_falling.zip", "75-cc0-breaking-falling-hit-sfx",
                 "75 CC0 breaking / falling / hit sfx", "rubberduck"),
    "swishes": ("swishes.zip", "swishes-sound-pack", "Swishes Sound Pack", "artisticdude"),
    "whoosh": ("whoosh2_0.wav", "air-whoosh", "Air whoosh", "pyranostudios"),
    "rpg": ("RPGsounds_Kenney.zip", "50-rpg-sound-effects", "50 RPG sound effects", "Kenney"),
    "scifi": ("sci-fi_sounds.zip", "sci-fi-sounds", "Sci-Fi Sounds", "Kenney"),
    "rpg80": ("80-CC0-RPG-SFX_0.zip", "80-cc0-rpg-sfx", "80 CC0 RPG SFX", "rubberduck"),
}
# name: (pack, file inside it, cut: (start s, length s) or None). A cut fades out over its last
# quarter.
SOUNDS = {
    "hit_light": ("hits", "hits/hit15.mp3.flac", None),
    "hit_medium": ("hits", "hits/hit29.mp3.flac", None),
    "hit_heavy": ("hits", "hits/hit33.mp3.flac", None),
    "block": ("blocks", "impact.8.ogg", None),
    "swing": ("swishes", "swishes/swish-3.wav", None),
    "swing_heavy": ("swishes", "swishes/swish-8.wav", None),
    "dodge": ("swishes", "swishes/swish-9.wav", None),
    "double_jump": ("swishes", "swishes/swish-1.wav", None),
    "dive": ("whoosh", "whoosh2_0.wav", (0.0, 0.6)),
    "jump": ("rpg", "OGG/cloth2.ogg", None),
    "land": ("rpg", "OGG/dropLeather.ogg", None),
    "step_1": ("rpg", "OGG/footstep06.ogg", None),
    "step_2": ("rpg", "OGG/footstep09.ogg", None),
    "ledge_grab": ("rpg", "OGG/handleSmallLeather.ogg", None),
    "shield_on": ("scifi", "Audio/forceField_000.ogg", (0.0, 0.35)),
    "charge": ("scifi", "Audio/forceField_001.ogg", None),
    "zap": ("scifi", "Audio/laserSmall_000.ogg", None),
    "burst": ("scifi", "Audio/explosionCrunch_000.ogg", None),
    "boost": ("scifi", "Audio/thrusterFire_001.ogg", (0.0, 0.5)),
    "shield_break": ("breaking", "bfh1_glass_breaking_01.ogg", None),
    "respawn": ("rpg80", "spell_01.ogg", None),
}
# name: (layers: (pack, file inside it, gain dB, extra ffmpeg filter or ""), filter on the mix,
# loudness boost dB). The layers start together and are mixed, then the mix filter makes them one
# dense sound; the boost makes it louder than the other fight sounds.
MIXES = {
    # KO: a sharp crack, a crunchy explosion and a deep boom, compressed so it hits hard.
    "ko": ([("hits", "hits/hit33.mp3.flac", 0.0, "highpass=f=200"),
            ("scifi", "Audio/explosionCrunch_001.ogg", -2.0, ""),
            ("scifi", "Audio/lowFrequency_explosion_000.ogg", 2.0, "bass=g=6:f=90")],
           "acompressor=threshold=-20dB:ratio=6:attack=2:release=200:makeup=4,"
           "alimiter=limit=0.95", 5.0),
}
CREDITS_START = "# Fight sounds (tools/gen_fight_sfx.py)"


def fetch(downloads, pack):
    """The pack's folder with its files unpacked, downloading it the first time."""
    archive, _, _, _ = PACKS[pack]
    folder = downloads / pack
    unpacked = folder / "unpacked"
    if unpacked.exists():
        return unpacked
    folder.mkdir(parents=True, exist_ok=True)
    target = folder / archive
    subprocess.run(["curl", "-sSfL", "-o", str(target), FILES + archive], check=True)
    unpacked.mkdir()
    if archive.endswith(".7z"):
        subprocess.run(["7z", "x", "-y", "-bso0", "-bsp0", str(target), f"-o{unpacked}"],
                       check=True)
    elif archive.endswith(".zip"):
        subprocess.run(["unzip", "-q", "-o", str(target), "-d", str(unpacked)], check=True)
    else:
        (unpacked / archive).write_bytes(target.read_bytes())
    return unpacked


def find(unpacked, inner):
    """The file inside a pack, wherever the archive's own top folder put it."""
    direct = unpacked / inner
    if direct.exists():
        return direct
    matches = [p for p in unpacked.rglob(Path(inner).name) if not p.name.startswith("._")]
    if not matches:
        raise FileNotFoundError(f"{inner} not in {unpacked}")
    return matches[0]


def mix(downloads, layers, mix_filter, target):
    """Mixes the layers (each with its gain and filter), then runs the mix filter over them."""
    command = ["ffmpeg", "-v", "error", "-y"]
    chains = []
    for i, (pack, inner, gain, extra) in enumerate(layers):
        command += ["-i", str(find(fetch(downloads, pack), inner))]
        filters = ",".join(f for f in [extra, f"volume={gain}dB"] if f)
        chains.append(f"[{i}:a]aresample=44100,aformat=channel_layouts=stereo,{filters}[l{i}]")
    inputs = "".join(f"[l{i}]" for i in range(len(layers)))
    chains.append(f"{inputs}amix=inputs={len(layers)}:duration=longest:normalize=0,{mix_filter}")
    subprocess.run(command + ["-filter_complex", ";".join(chains), str(target)], check=True)


def build(downloads, out, only=()):
    out.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory() as tmp:
        for name, (layers, mix_filter, boost) in MIXES.items():
            if only and name not in only:
                continue
            mixed = Path(tmp) / f"{name}.wav"
            mix(downloads, layers, mix_filter, mixed)
            prepare_sfx(str(mixed), str(out / f"{name}.wav"), boost)
            print(name)
        for name, (pack, inner, cut) in SOUNDS.items():
            if only and name not in only:
                continue
            source = find(fetch(downloads, pack), inner)
            if cut:
                start, length = cut
                fade = length / 4
                cut_file = Path(tmp) / f"{name}.wav"
                subprocess.run(["ffmpeg", "-v", "error", "-y", "-ss", str(start), "-t", str(length),
                                "-i", str(source), "-af", f"afade=t=out:st={length - fade}:d={fade}",
                                str(cut_file)], check=True)
                source = cut_file
            prepare_sfx(str(source), str(out / f"{name}.wav"))
            print(name)
    write_credits(out.parent / "CREDITS.txt")


def write_credits(path):
    """Rewrites the fight section of the credits, keeping the sections before and after it."""
    text = path.read_text() if path.exists() else ""
    before, after = text.rstrip() + "\n", ""
    if CREDITS_START in text:
        before = text[:text.index(CREDITS_START)].rstrip() + "\n"
        rest = text[text.index(CREDITS_START) + len(CREDITS_START):].splitlines(keepends=True)
        # The section is its header lines, "fight/..." entries, their indented lines and blanks.
        for i, line in enumerate(rest):
            if line.strip() and not line.startswith((" ", "fight/", "All CC0", "Changes:")):
                after = "\n" + "".join(rest[i:])
                break
    lines = ["", CREDITS_START, "", "All CC0 (public domain): http://creativecommons.org/publicdomain/zero/1.0/",
             "Changes: cut where noted, silence trimmed, loudness normalized, 44.1 kHz WAV.", ""]
    for name, (pack, inner, cut) in SOUNDS.items():
        _, page, title, author = PACKS[pack]
        note = f", cut to {cut[1]} s with a fade-out" if cut else ""
        lines.append(f"fight/{name}.wav")
        lines.append(f"  \"{Path(inner).name}\" from \"{title}\" by {author}, {PAGE}{page}{note}")
    for name, (layers, _, boost) in MIXES.items():
        lines.append(f"fight/{name}.wav (a mix of these, compressed, {boost:+.0f} dB)")
        for pack, inner, _, _ in layers:
            _, page, title, author = PACKS[pack]
            lines.append(f"  \"{Path(inner).name}\" from \"{title}\" by {author}, {PAGE}{page}")
    path.write_text(before + "\n".join(lines) + "\n" + after)


if __name__ == "__main__":
    build(Path(sys.argv[1]), Path(sys.argv[2]), tuple(sys.argv[3:]))
