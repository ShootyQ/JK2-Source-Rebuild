#!/usr/bin/env python3
r"""
tools/jkl_to_godot.py — Convert any JK: Dark Forces II .JKL (or .GOB) map
into a 1:1 Godot 4 .OBJ + ready-to-play .TSCN scene with automatic Trimesh
collisions, PBR/flowing-water material mapping, and original MP SpawnPoints!

Usage (from the repo root):
  # List all maps inside JK1MP.GOB:
  python tools/jkl_to_godot.py "C:\...\Episode\JK1MP.GOB" --list

  # Convert Canyon Oasis from JK1MP.GOB straight into Godot:
  python tools/jkl_to_godot.py "C:\...\Episode\JK1MP.GOB" --map oasis

  # Convert a standalone custom .jkl or .gob (e.g., Bear's map!):
  python tools/jkl_to_godot.py "C:\path\to\mymap.jkl"
"""

import argparse
import math
import re
import struct
import sys
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parent.parent
MODELS_OUT = REPO_ROOT / "assets" / "models" / "maps"
SCENES_OUT = REPO_ROOT / "scenes" / "maps"

# 1 JKU = 10.0 Godot meters (matches JK's 0.18 JKU player -> Godot's 1.8m player!)
DEFAULT_SCALE = 10.0

# JK surface flags for sky (skip so Godot's real sky/sunlight shines through)
SITH_SURFACE_HORIZON_SKY = 0x200
SITH_SURFACE_CEILING_SKY = 0x400


def read_gob_entries(gob_path: Path) -> dict[str, bytes]:
    data = gob_path.read_bytes()
    if len(data) < 16 or data[:4] != b"GOB ":
        raise ValueError(f"{gob_path} is not a valid JK GOB 2.0 archive.")
    _, ver, tbl_off = struct.unpack_from("<4sLL", data, 0)
    (num_files,) = struct.unpack_from("<L", data, tbl_off)
    entries = {}
    pos = tbl_off + 4
    for _ in range(num_files):
        off, sz, raw_name = struct.unpack_from("<LL128s", data, pos)
        pos += 136
        name = raw_name.split(b"\x00", 1)[0].decode("latin-1").replace("\\", "/")
        entries[name.lower()] = data[off : off + sz]
    return entries


def parse_jkl(text: str):
    """Parse MATERIALS, GEORESOURCE (verts/uvs/surfaces), and THINGS (walkplayer spawns)."""
    materials: list[str] = []
    verts: list[tuple[float, float, float]] = []
    uvs: list[tuple[float, float]] = []
    surfaces: list[dict] = []
    spawns: list[tuple[float, float, float, float]] = []  # (x, y, z, yaw_deg)

    section = ""
    sub = ""
    lines = text.splitlines()
    for raw in lines:
        line = raw.split("#", 1)[0].strip()
        if not line:
            continue
        low = line.lower()
        if low.startswith("section:"):
            section = low.split(":", 1)[1].strip()
            sub = ""
            continue

        if section == "materials":
            if low.startswith("world materials") or low == "end":
                continue
            m = re.match(r"^\d+:\s+(\S+)", line)
            if m:
                materials.append(m.group(1).lower())

        elif section == "georesource":
            if low.startswith("world colormaps"):
                sub = "colormaps"
                continue
            elif low.startswith("world vertices"):
                sub = "verts"
                continue
            elif low.startswith("world texture vertices"):
                sub = "uvs"
                continue
            elif low.startswith("world adjoins"):
                sub = "adjoins"
                continue
            elif low.startswith("world surfaces"):
                sub = "surfaces"
                continue

            if sub == "verts":
                m = re.match(r"^\d+:\s+([-\d.eE+]+)\s+([-\d.eE+]+)\s+([-\d.eE+]+)", line)
                if m:
                    verts.append((float(m.group(1)), float(m.group(2)), float(m.group(3))))
            elif sub == "uvs":
                m = re.match(r"^\d+:\s+([-\d.eE+]+)\s+([-\d.eE+]+)", line)
                if m:
                    uvs.append((float(m.group(1)), float(m.group(2))))
            elif sub == "surfaces":
                # Stop when we reach the surface normals list (4 tokens: "0: nx ny nz")
                tokens = line.replace(",", " ").split()
                if len(tokens) < 12 or not tokens[0].endswith(":"):
                    if len(tokens) == 4 and tokens[0].endswith(":"):
                        sub = "normals"
                    continue
                try:
                    mat_idx = int(tokens[1])
                    surf_flags = int(tokens[2], 16)
                    geo_mode = int(tokens[4])
                    n_verts = int(tokens[9])
                except ValueError:
                    continue

                # Skip invisible adjoins and skyboxes
                if mat_idx < 0 or geo_mode == 0:
                    continue
                if surf_flags & (SITH_SURFACE_HORIZON_SKY | SITH_SURFACE_CEILING_SKY):
                    continue

                v_idxs = []
                uv_idxs = []
                idx = 10
                for _ in range(n_verts):
                    if idx + 1 >= len(tokens):
                        break
                    v_idxs.append(int(tokens[idx]))
                    uv_idxs.append(int(tokens[idx + 1]))
                    idx += 2

                if len(v_idxs) >= 3:
                    surfaces.append({
                        "mat_idx": mat_idx,
                        "v_idxs": v_idxs,
                        "uv_idxs": uv_idxs,
                    })

        elif section == "things":
            if low.startswith("world things") or low == "end":
                continue
            tokens = line.split()
            if len(tokens) >= 10 and tokens[1].lower() == "walkplayer":
                try:
                    x, y, z = float(tokens[3]), float(tokens[4]), float(tokens[5])
                    yaw = float(tokens[7])
                    spawns.append((x, y, z, yaw))
                except ValueError:
                    pass

    return materials, verts, uvs, surfaces, spawns


def jk_to_godot(x: float, y: float, z: float, scale: float) -> tuple[float, float, float]:
    """Right-handed Z-up (JK) -> Right-handed Y-up (Godot)."""
    return (x * scale, z * scale, -y * scale)


def write_obj_and_mtl(
    map_slug: str,
    materials: list[str],
    verts: list[tuple[float, float, float]],
    uvs: list[tuple[float, float]],
    surfaces: list[dict],
    scale: float,
) -> tuple[Path, Path]:
    MODELS_OUT.mkdir(parents=True, exist_ok=True)
    obj_path = MODELS_OUT / f"{map_slug}.obj"
    mtl_path = MODELS_OUT / f"{map_slug}.mtl"

    # Group surfaces by material name so Godot creates one clean surface slot per MAT
    by_mat: dict[str, list[dict]] = {}
    for s in surfaces:
        mi = s["mat_idx"]
        mname = materials[mi] if 0 <= mi < len(materials) else f"mat_{mi}"
        clean_name = re.sub(r"[^a-zA-Z0-9_.-]", "_", mname)
        by_mat.setdefault(clean_name, []).append(s)

    # Write minimal .mtl (auto_collision_map.gd overrides these with PBR/water materials!)
    mtl_lines = [f"# Auto-generated MTL for JK map: {map_slug}"]
    for mname in sorted(by_mat.keys()):
        mtl_lines += [f"newmtl {mname}", "Kd 0.65 0.60 0.55", ""]
    mtl_path.write_text("\n".join(mtl_lines), encoding="utf-8")

    # Write .obj
    obj_lines = [
        f"# Converted from JK: DF2 JKL -> Godot 4 (scale={scale})",
        f"mtllib {map_slug}.mtl",
        f"o {map_slug}",
    ]
    for x, y, z in verts:
        gx, gy, gz = jk_to_godot(x, y, z, scale)
        obj_lines.append(f"v {gx:.4f} {gy:.4f} {gz:.4f}")

    if not uvs:
        uvs = [(0.0, 0.0)]
    for u, v in uvs:
        obj_lines.append(f"vt {u / 256.0:.4f} {-v / 256.0:.4f}")

    tri_count = 0
    for mname in sorted(by_mat.keys()):
        obj_lines.append(f"g {mname}")
        obj_lines.append(f"usemtl {mname}")
        for s in by_mat[mname]:
            vs = s["v_idxs"]
            us = s["uv_idxs"]
            # Fan-triangulate N-gon with Godot front-facing winding
            for k in range(1, len(vs) - 1):
                v0, v1, v2 = vs[0] + 1, vs[k] + 1, vs[k + 1] + 1
                u0 = (us[0] + 1) if us[0] < len(uvs) else 1
                u1 = (us[k] + 1) if us[k] < len(uvs) else 1
                u2 = (us[k + 1] + 1) if us[k + 1] < len(uvs) else 1
                obj_lines.append(f"f {v0}/{u0} {v2}/{u2} {v1}/{u1}")
                tri_count += 1

    obj_path.write_text("\n".join(obj_lines) + "\n", encoding="utf-8")
    print(f"Wrote {obj_path.relative_to(REPO_ROOT)} ({len(verts)} verts, {tri_count} tris, {len(by_mat)} materials)")
    return obj_path, mtl_path


def write_godot_scene(map_slug: str, spawns: list[tuple[float, float, float, float]], scale: float) -> Path:
    SCENES_OUT.mkdir(parents=True, exist_ok=True)
    scene_path = SCENES_OUT / f"{map_slug}.tscn"

    lines = [
        '[gd_scene load_steps=5 format=3]',
        '',
        '[ext_resource type="Script" path="res://scripts/maps/auto_collision_map.gd" id="1_auto"]',
        '',
        '[sub_resource type="ProceduralSkyMaterial" id="SkyMat_canyon"]',
        'sky_top_color = Color(0.18, 0.36, 0.62, 1)',
        'sky_horizon_color = Color(0.82, 0.58, 0.36, 1)',
        'ground_bottom_color = Color(0.16, 0.12, 0.09, 1)',
        'ground_horizon_color = Color(0.55, 0.40, 0.25, 1)',
        '',
        '[sub_resource type="Sky" id="Sky_canyon"]',
        'sky_material = SubResource("SkyMat_canyon")',
        '',
        '[sub_resource type="Environment" id="Env_canyon"]',
        'background_mode = 2',
        'sky = SubResource("Sky_canyon")',
        'ambient_light_source = 3',
        'ambient_light_energy = 0.65',
        'tonemap_mode = 3',
        'glow_enabled = true',
        'glow_intensity = 0.75',
        'glow_bloom = 0.22',
        'fog_enabled = true',
        'fog_light_color = Color(0.68, 0.52, 0.38, 1)',
        'fog_density = 0.0015',
        '',
        f'[node name="{map_slug}" type="Node3D"]',
        'script = ExtResource("1_auto")',
        '',
        '[node name="WorldEnvironment" type="WorldEnvironment" parent="."]',
        'environment = SubResource("Env_canyon")',
        '',
        '[node name="SunLight" type="DirectionalLight3D" parent="."]',
        'transform = Transform3D(0.866, -0.354, 0.354, 0, 0.707, 0.707, -0.5, -0.612, 0.612, 0, 25, 0)',
        'light_color = Color(1.0, 0.88, 0.70, 1)',
        'light_energy = 1.65',
        'shadow_enabled = true',
        '',
        '[node name="MapMesh" type="MeshInstance3D" parent="."]',
        '',
        '[node name="SpawnPoints" type="Node3D" parent="."]',
    ]

    if not spawns:
        spawns = [(0.0, 0.0, 0.2, 0.0)]

    for idx, (x, y, z, yaw_deg) in enumerate(spawns):
        gx, gy, gz = jk_to_godot(x, y, z, scale)
        rad = math.radians(yaw_deg)
        c, s = math.cos(rad), math.sin(rad)
        lines += [
            '',
            f'[node name="Spawn_{idx + 1}" type="Marker3D" parent="SpawnPoints"]',
            f'transform = Transform3D({c:.4f}, 0, {s:.4f}, 0, 1, 0, {-s:.4f}, 0, {c:.4f}, {gx:.4f}, {gy + 0.5:.4f}, {gz:.4f})',
        ]

    scene_path.write_text("\n".join(lines) + "\n", encoding="utf-8")
    print(f"Wrote {scene_path.relative_to(REPO_ROOT)} ({len(spawns)} spawn points)")
    return scene_path


def main():
    ap = argparse.ArgumentParser(description="Convert JK: DF2 .JKL or .GOB maps into Godot 4 .OBJ + .TSCN")
    ap.add_argument("input", type=Path, help="Path to a .gob or .jkl file")
    ap.add_argument("--list", action="store_true", help="List all .jkl maps inside a .gob archive")
    ap.add_argument("--map", type=str, default="", help="Substring of .jkl filename to extract from .gob (e.g. oasis)")
    ap.add_argument("--name", type=str, default="", help="Optional output scene name (defaults to JKL stem)")
    ap.add_argument("--scale", type=float, default=DEFAULT_SCALE, help="JKU to Godot meters scale (default 10.0)")
    args = ap.parse_args()

    inp: Path = args.input
    if not inp.exists():
        sys.exit(f"File not found: {inp}")

    if inp.suffix.lower() == ".gob":
        entries = read_gob_entries(inp)
        jkls = sorted(k for k in entries if k.endswith(".jkl"))
        if args.list:
            # Try to read real in-game titles from episode.jk + jkstrings.uni
            titles: dict[str, str] = {}
            uni_strings: dict[str, str] = {}
            for k, v in entries.items():
                if k.endswith(".uni"):
                    txt = v.decode("utf-16-le", errors="ignore") if b"\x00" in v[:64] else v.decode("latin-1", errors="ignore")
                    for uline in txt.splitlines():
                        um = re.match(r'^"([^"]+)"\s+\d+\s+"([^"]+)"', uline.strip())
                        if um:
                            uni_strings[um.group(1).lower()] = um.group(2)
            for k, v in entries.items():
                if k.endswith("episode.jk"):
                    ep_txt = v.decode("latin-1", errors="ignore")
                    for eline in ep_txt.splitlines():
                        eparts = eline.split()
                        if len(eparts) >= 4 and eparts[3].lower().endswith(".jkl"):
                            jkl_name = eparts[3].lower()
                            # JK level title keys are usually LEVEL_TITLE_<jkl_stem> or similar
                            stem = Path(jkl_name).stem.lower()
                            for uk, uv in uni_strings.items():
                                if stem in uk or jkl_name in uk:
                                    titles[jkl_name] = uv
                                    break
            print(f"Found {len(jkls)} JKL map(s) in {inp.name}:")
            for k in jkls:
                base = Path(k).name.lower()
                title = titles.get(base, "")
                # Also peek at colormap/first few MATs as a quick hint
                jtxt = entries[k].decode("latin-1", errors="ignore")
                cmps = re.findall(r"^\d+:\s+(\S+\.cmp)", jtxt, re.M | re.I)
                hint = f" — {title}" if title else ""
                if cmps:
                    hint += f"  [colormap: {cmps[0]}]"
                print(f"  {k}{hint}")
            if uni_strings:
                lvl_strs = [(uk, uv) for uk, uv in uni_strings.items() if "level" in uk or "canyon" in uv.lower() or "oasis" in uv.lower() or "bespin" in uv.lower() or "jedi" in uv.lower()]
                if lvl_strs:
                    print("\nMap titles found in strings:")
                    for uk, uv in lvl_strs[:15]:
                        print(f"  {uk}: {uv}")
            return
        if not jkls:
            sys.exit(f"No .jkl files found inside {inp.name}")
        if args.map:
            matches = [k for k in jkls if args.map.lower() in k]
            if not matches:
                sys.exit(f"No map matching '{args.map}'. Available: {', '.join(jkls)}")
            chosen = matches[0]
        else:
            chosen = jkls[0]
        print(f"Extracting {chosen} from {inp.name}...")
        jkl_text = entries[chosen].decode("latin-1", errors="ignore")
        map_slug = args.name or Path(chosen).stem.lower()
    else:
        jkl_text = inp.read_text(encoding="latin-1", errors="ignore")
        map_slug = args.name or inp.stem.lower()

    map_slug = re.sub(r"[^a-zA-Z0-9_-]", "_", map_slug)
    materials, verts, uvs, surfaces, spawns = parse_jkl(jkl_text)
    if not verts or not surfaces:
        sys.exit("Failed to parse geometry from JKL (no vertices or surfaces found).")

    write_obj_and_mtl(map_slug, materials, verts, uvs, surfaces, args.scale)
    write_godot_scene(map_slug, spawns, args.scale)
    if (Path(chosen) if inp.suffix.lower() == ".gob" else inp).stem.lower() == "m10":
        from oasis_stations import write_pickups
        write_pickups(jkl_text, args.scale)
    print(f"\nDone! Open scenes/maps/{map_slug}.tscn in Godot 4 (or add it to MAPS in scripts/main.gd)!")


if __name__ == "__main__":
    main()
