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


def read_gob_wavs(gob_path: Path) -> dict[str, bytes]:
    data = gob_path.read_bytes()
    if len(data) < 16 or data[:4] != b"GOB ":
        return {}
    _, _ver, tbl_off = struct.unpack_from("<4sLL", data, 0)
    (num_files,) = struct.unpack_from("<L", data, tbl_off)
    wavs: dict[str, bytes] = {}
    pos = tbl_off + 4
    for _ in range(num_files):
        off, sz, raw_name = struct.unpack_from("<LL128s", data, pos)
        pos += 136
        name = raw_name.split(b"\x00", 1)[0].decode("latin-1").replace("\\", "/").lower()
        if name.endswith(".wav"):
            wavs[name] = data[off : off + sz]
    return wavs


def collect_gobs(target: Path) -> list[Path]:
    if target.is_file() and target.suffix.lower() == ".gob":
        return [target]
    gobs: list[Path] = []
    for sub in ["Resource", "Episode", "."]:
        d = target / sub
        if d.is_dir():
            for p in sorted(d.glob("*.gob")) + sorted(d.glob("*.GOB")):
                if p not in gobs:
                    gobs.append(p)
    return gobs


def main() -> None:
    ap = argparse.ArgumentParser(description="Extract classic JK: DF2 sounds from local GOB archives")
    ap.add_argument("path", type=Path, help="Path to your Star Wars Jedi Knight install folder (or a single .gob)")
    ap.add_argument("--list", action="store_true", help="List all .wav filenames found inside the GOBs")
    args = ap.parse_args()

    if not args.path.exists():
        sys.exit(f"Path not found: {args.path}")

    gobs = collect_gobs(args.path)
    if not gobs:
        sys.exit(f"No .gob archives found in {args.path}")

    all_wavs: dict[str, bytes] = {}
    for g in gobs:
        found = read_gob_wavs(g)
        if found:
            print(f"Scanned {g.name}: {len(found)} .wav files")
            for k, v in found.items():
                if k not in all_wavs:
                    all_wavs[k] = v

    if args.list:
        for name in sorted(all_wavs.keys()):
            print(f"  {name}")
        print(f"\nTotal: {len(all_wavs)} .wav files")
        return

    AUDIO_OUT.mkdir(parents=True, exist_ok=True)
    wav_names = sorted(all_wavs.keys())
    extracted = 0

    for out_name, patterns in SOUND_MAP.items():
        match_key = None
        for pat in patterns:
            for wn in wav_names:
                base = Path(wn).name
                if pat in base:
                    match_key = wn
                    break
            if match_key:
                break
        if match_key:
            out_path = AUDIO_OUT / out_name
            out_path.write_bytes(all_wavs[match_key])
            print(f"  [OK] {out_name:18s} <- {match_key} ({len(all_wavs[match_key]) // 1024} KB)")
            extracted += 1
        else:
            print(f"  [--] {out_name:18s} (no match found; run with --list to inspect names)")

    print(f"\nExtracted {extracted}/{len(SOUND_MAP)} sounds into {AUDIO_OUT.relative_to(REPO_ROOT)}!")
    print("Just press F5 in Godot — sounds load automatically!")


if __name__ == "__main__":
    main()
