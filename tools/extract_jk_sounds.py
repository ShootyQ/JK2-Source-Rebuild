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
    "rifle_fire.wav":   ["stfire", "strifle", "rifle-1", "rifle", "strfl", "stlaser", "st_fire", "laser1", "blaster"],
    "explosion.wav":    ["thermdet", "explod", "exp01", "exp1", "deton", "boom"],
    "td_arm.wav":       ["thermdet_a", "tdarm", "therm_on", "thermon", "detarm"],
    "td_beep.wav":      ["thermlp", "tdbeep", "thermbeep", "detbeep", "beep01"],
    "td_bounce.wav":    ["thermbnc", "tdbounce", "detbnc", "bounce", "metalhit"],
    "td_throw.wav":     ["throw01", "tdthrow", "thermthw", "whoosh"],
    "step_rock.wav":    ["footstep", "runstone", "stepstone", "walkstone", "dirtstep", "f_stone", "step01", "fs_"],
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
            if not name.endswith((".wav", ".snd")) and name.split("/")[-1] != "m10.jkl":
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


def extract(gobs, out, listing=False, oasis=False):
    catalog = {"files": [], "aliases": {}, "missing": []}
    wavs = {}
    level = None
    library = out / "library"
    if not listing:
        library.mkdir(parents=True, exist_ok=True)
        (library / ".gdignore").touch()
    for index, path in enumerate(gobs):
        try:
            for i, (name, data) in enumerate(entries(path)):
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
    args = ap.parse_args()
    if not args.path.exists():
        sys.exit(f"Path not found: {args.path}")
    gobs = collect_gobs(args.path)
    if not gobs:
        sys.exit("No GOB archives found")
    try:
        extract(gobs, AUDIO_OUT, args.list, args.oasis)
    except (ValueError, OSError) as error:
        sys.exit(str(error))


if __name__ == "__main__":
    main()
