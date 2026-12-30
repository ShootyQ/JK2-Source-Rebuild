#!/usr/bin/env python3
r"""
tools/extract_jk_sounds.py — Extract classic JK: Dark Forces II .WAV sound effects
from your local Steam install (Resource\Res2.gob / Res1hi.gob / Episode\JK1MP.GOB)
into assets/audio/jk/ (gitignored — never pushed to GitHub!).

Usage (from the repo root):
  python tools/extract_jk_sounds.py "C:\Program Files (x86)\Steam\steamapps\common\Star Wars Jedi Knight"
  python tools/extract_jk_sounds.py "C:\Program Files (x86)\Steam\steamapps\common\Star Wars Jedi Knight" --list
"""

import argparse
import json
import re
import struct
import sys
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parent.parent
AUDIO_OUT = REPO_ROOT / "assets" / "audio" / "jk"

# Canonical output filename -> ordered list of substring patterns to match inside JK GOBs
SOUND_MAP: dict[str, list[str]] = {
    "saber_on.wav":     ["lghtsbron", "ltsaberon", "lt_saber_on", "ltson", "saber_on", "saberon", "ltsbron", "sbron"],
    "saber_off.wav":    ["lghtsbroff", "ltsaberoff", "lt_saber_off", "ltsoff", "saber_off", "saberoff", "ltsbroff", "sbroff"],
    "saber_hum.wav":    ["lghtsbrhum", "ltsaberlp", "ltsaberhum", "saberhum", "saberlp", "ltsbrhum", "ltshum", "hum01"],
    "saber_swing.wav":  ["lghtsbrswg", "ltsabersw", "ltsbrswg", "sabersw", "swng01", "swing01", "swg01", "swing1"],
    "bryar_fire.wav":   ["pistol-1", "bryar", "pistolfir", "pistol1", "blaster1"],
    "rifle_fire.wav":   ["trprsht1.wav"],
    "explosion.wav":    ["expl_06.wav"],
    "td_arm.wav":       ["thermclick01.wav"],
    "td_beep.wav":      ["thermclick02.wav"],
    "td_bounce.wav":    ["thermal1.wav"],
    "td_throw.wav":     ["thermalthrow01.wav"],
    "force_throw.wav": ["forcethrow01.wav"],
    "weapon_swap.wav": ["putweaponaway01.wav"],
    "step_rock.wav":    ["kylerun01.wav"],
    "step_metal.wav":   ["runmetal", "stepmetal", "walkmetal", "f_metal", "metalstep"],
    "land_soft.wav":    ["landstone", "landdirt", "land01", "land1", "hitground"],
    "land_hard.wav":    ["landhard", "fallhit", "land02", "fall01", "thud"],
    "force_jump.wav":   ["forcejump", "fjump", "jump01", "jump1"],
    "force_speed.wav":  ["forcespeed", "fspeed", "speed01"],
    "water_splash.wav": ["splash", "wtrsplsh", "enterwtr", "waterin"],
    "water_under.wav":  ["underwtr", "underwater", "submerge", "swim"],
    "ambient_water.wav":["waterfall", "wtrfall", "waterlp", "river", "stream"],
    "ambient_wind.wav": ["wind", "desert", "canyon", "amb_out", "outdoor"],
}


def entries(path):
    """Read only relevant files, including the optional original multiplayer map."""
    with path.open("rb") as f:
        magic, _, table = struct.unpack("<4sLL", f.read(12))
        if magic != b"GOB ":
            raise ValueError("bad GOB header")
        size = path.stat().st_size
        f.seek(table)
        count, = struct.unpack("<L", f.read(4))
        if table + 4 + count * 136 > size:
            raise ValueError("truncated GOB directory")
        for i in range(count):
            f.seek(table + 4 + i * 136)
            off, length, raw = struct.unpack("<LL128s", f.read(136))
            name = raw.split(b"\0", 1)[0].decode("latin1").replace(chr(92), "/").lower()
            weapon = name.endswith(".cog") and length <= 1024 * 1024
            if not weapon and not name.endswith((".wav", ".snd")) and name.split("/")[-1] != "m10.jkl":
                continue
            if off + length > size:
                raise ValueError("truncated " + name)
            f.seek(off)
            yield name, f.read(length)


def collect_gobs(target):
    if target.is_file():
        return [target] if target.suffix.lower() == ".gob" else []
    dirs = {p.name.lower(): p for p in target.iterdir() if p.is_dir()}
    return [p for d in [dirs.get("resource"), dirs.get("episode"), target] if d
            for p in sorted(d.iterdir(), key=lambda p: p.name.lower())
            if p.is_file() and p.suffix.lower() == ".gob"]


def sound_events(data):
    events = []
    for line in data.decode("latin1").splitlines():
        fields = line.partition("#")[0].split()
        if len(fields) >= 2 and fields[1].lower().endswith(".wav"):
            events.append({"event": fields[0], "wav": fields[1].lower().replace(chr(92), "/"),
                           "parameters": fields[2:]})
    return events


def script_text(data):
    raw = data.decode("latin1").lower().replace(chr(92), "/")
    return re.sub(r"(?m)#.*$|//.*$", "", raw)


def sound_symbols(text):
    return dict(re.findall(r'\bsound\s+(\w+)\s*=\s*["\']?(?:[\w.-]+/)*([\w.-]+\.wav)\b', text))


def secondary_cue(data):
    """Resolve the sound argument in alternate fire, without executing COG."""
    text = script_text(data)
    sounds = sound_symbols(text)
    alt = r"alt|second|_?2$"
    # A mode check is stronger evidence than a numbered sound declaration.
    for found in re.finditer(r"\b(fireprojectile\w*|playsound(?:thing|pos|local))\s*\(([^;]*)", text):
        args = [arg.strip() for arg in found[2].split(",")]
        projectile = found[1].startswith("fireprojectile")
        if projectile and len(args) < 3:
            continue
        sound = args[2] if projectile else args[0]
        if sound not in sounds:
            continue
        if projectile and re.search(alt, args[1]):
            return sounds[sound]
        before = text[:found.start()]
        if re.search(r"(?:if\s*\(\s*(?:\w*mode|getsourceref\(\))\s*(?:==\s*1|!=\s*0)\s*\)"
                     r"|(?:altfire|fire2|secondary)\s*:)[^{}]*\{?[^{}]*$", before):
            return sounds[sound]
        if re.search(r"if\s*\(\s*\w*mode\s*==\s*0\s*\)\s*\{[^{}]*\}\s*else\s*\{[^{}]*$", before):
            return sounds[sound]
    for key, wav in sounds.items():
        if re.search(r"alt|second|fire.*2|2.*fire", key):
            return wav
    return None


def audition(library, catalog, choices):
    """Play the extracted files directly on Windows, keeping the choice local."""
    import winsound
    files = {row["source"].split("/")[-1]: row["file"] for row in reversed(catalog["files"])}
    names = sorted(name for name in choices if name in files)
    if not names:
        print("No matching WAVs to preview.")
        return
    while True:
        for i, name in enumerate(names, 1):
            print(f"{i}: {name}", flush=True)
            try:
                winsound.PlaySound(str(library / files[name]), winsound.SND_FILENAME | winsound.SND_NODEFAULT)
            except RuntimeError:
                print("Windows could not play this recording.")
        choice = input("Secondary number, R to replay, or Enter to keep current: ").strip().lower()
        if not choice:
            return
        if choice.isdecimal() and 1 <= int(choice) <= len(names):
            selected = names[int(choice) - 1]
            (library / "secondary.txt").write_text(selected, encoding="utf-8")
            print("Saved local concussion secondary:", selected)
            return


def audition_menu(library, catalog):
    """Preview likely menu effects by number without saving a cue assignment."""
    import winsound

    files = {}
    for row in catalog["files"]:
        name = row["source"].rsplit("/", 1)[-1].lower()
        if re.fullmatch(r"(?:beep\d*|[a-z]*click\d*|(?:menu|gui|ui)[_-]?(?:select|accept|confirm|hover|move|back)\d*)\.wav", name):
            files.setdefault(name, row["file"])
    names = sorted(files)
    if not names:
        print("No menu sound candidates found in these archives.")
        return

    print("\nMenu sound candidates from your local install")
    for index, name in enumerate(names, 1):
        print(f"  {index}. {name}")

    while True:
        choice = input("Play a number, A for all, or Enter to quit: ").strip().lower()
        if not choice:
            return
        if choice == "a":
            selected = names
        elif choice.isascii() and choice.isdecimal() and len(choice) <= len(str(len(names))) and 1 <= int(choice) <= len(names):
            selected = [names[int(choice) - 1]]
        else:
            print("Choose a number from the list or A.")
            continue
        for name in selected:
            print(f"Playing {name}", flush=True)
            try:
                winsound.PlaySound(str(library / files[name]), winsound.SND_FILENAME | winsound.SND_NODEFAULT)
            except RuntimeError:
                print("Windows could not play this recording.")


def extract(gobs, out, listing=False, oasis=False, preview=False, preview_menu=False):
    catalog = {"files": [], "aliases": {}, "missing": []}
    wavs = {}
    bindings = set()
    choices = {"concuss1.wav", "concuss5.wav"}
    level = None
    library = out / "library"
    if not listing:
        library.mkdir(parents=True, exist_ok=True)
        (library / ".gdignore").touch()
    for index, path in enumerate(gobs):
        try:
            for i, (name, data) in enumerate(entries(path)):
                if name.endswith(".cog"):
                    text = script_text(data)
                    if ("conc" in name.split("/")[-1] or
                            ("concuss" in text and "fireprojectile" in text and ("weapon" in text or "weap" in name))):
                        symbols = sound_symbols(text)
                        choices.update(symbols.values())
                        print("Concussion script:", name, symbols)
                        cue = secondary_cue(data)
                        if cue:
                            bindings.add(cue)
                    continue
                if name.endswith(".jkl"):
                    if path.name.lower() == "jk1mp.gob" or len(gobs) == 1:
                        level = data
                    continue
                if listing:
                    print(path.name, name)
                    continue
                # Never use archive paths as filesystem paths. Keep duplicate variants.
                base = re.sub("[^a-z0-9_.-]", "_", name.split("/")[-1])
                dest = library / f"{index:03}_{i:05}_{base}"
                dest.write_bytes(data)
                row = {"archive": path.name, "source": name, "file": dest.name}
                if name.endswith(".snd"):
                    row["events"] = sound_events(data)
                else:
                    wavs.setdefault(name, dest)
                catalog["files"].append(row)
        except (ValueError, struct.error) as error:
            print(f"Skipping damaged archive {path}: {error}", file=sys.stderr)
    if listing:
        return
    if catalog["files"]:
        names = sorted(wavs)
        secondary = next(iter(bindings)) if len(bindings) == 1 else None
        if secondary and any(n.split("/")[-1] == secondary for n in names):
            catalog["concussion_secondary"] = secondary
            print("Concussion secondary from weapon script:", secondary)
        else:
            print("No explicit concussion secondary binding found. Using primary concuss5.wav if available.")
        for alias, patterns in SOUND_MAP.items():
            source = next((n for pat in patterns for n in names if pat in n.split("/")[-1]), None)
            if source:
                (out / alias).write_bytes(wavs[source].read_bytes())
                catalog["aliases"][alias] = wavs[source].name
            else:
                catalog["missing"].append(alias)
        (library / "catalog.json").write_text(json.dumps(catalog, indent=2), encoding="utf-8")
        classes = sum("events" in row for row in catalog["files"])
        print(f"{len(catalog['files'])-classes} WAV, {classes} SND, {len(catalog['aliases'])} aliases")
        print("Catalog:", library / "catalog.json")
        if preview:
            audition(library, catalog, choices)
        if preview_menu:
            audition_menu(library, catalog)
        if (library / "secondary.txt").exists():
            print("Local override:", (library / "secondary.txt").read_text(encoding="utf-8").strip())
    else:
        print("No audio found in selected archives.", file=sys.stderr)
    if oasis:
        if not level:
            raise ValueError("Could not find m10.jkl in Episode/JK1MP.GOB")
        from oasis_stations import write_pickups
        write_pickups(level.decode("latin1"))
    if not catalog["files"]:
        raise ValueError("Check your Resource folder")


def main():
    ap = argparse.ArgumentParser(description="Index local JK sounds and sound classes")
    ap.add_argument("path", type=Path, help="JK install directory or GOB")
    ap.add_argument("--list", action="store_true", help="List WAV and SND entries without writing")
    ap.add_argument("--oasis", action="store_true", help="Also import m10 pickups for existing maps")
    preview = ap.add_mutually_exclusive_group()
    preview.add_argument("--preview-menu", action="store_true", help="Listen to local menu sound candidates on Windows")
    preview.add_argument("--preview-concussion", action="store_true", help="Play and select a local secondary cue on Windows")
    args = ap.parse_args()
    if args.preview_concussion or args.preview_menu:
        if sys.platform != "win32":
            ap.error("Audio previews use Windows audio")
        if args.list:
            ap.error("Audio previews require extraction and cannot be combined with --list")
    if not args.path.exists():
        sys.exit(f"Path not found: {args.path}")
    gobs = collect_gobs(args.path)
    if not gobs:
        sys.exit("No GOB archives found")
    try:
        extract(gobs, AUDIO_OUT, args.list, args.oasis, args.preview_concussion, args.preview_menu)
    except (ValueError, OSError) as error:
        sys.exit(str(error))


if __name__ == "__main__":
    main()
