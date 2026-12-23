"""Recover m10 supplies and recessed rack dimensions from local JK level data."""
from collections import Counter, defaultdict
import json
import math
from pathlib import Path
import re

OUTPUT = Path(__file__).resolve().parents[1] / "assets/models/maps/m10_pickups.json"

# Match template names, never projectile/explosion templates by substring.
ALIASES = {
    "concussion": "concrifle concussionrifle concussion",
    "shield": "shieldrecharge shield",
    "fullshield": "fullshield",
    "health": "healthpack",
    "bacta": "bactatank bacta",
    "energy": "energy energycell energycells ecell ecells",
    "power": "power powercell powercells pcell pcells",
    "rail": "railcharge railcharges railammo railgunammo raildetammo rails",
    "rifle": "strifle stormrifle stormtrooperrifle rifle",
    "bryar": "bryar bryarpistol",
    "crossbow": "crossbow bowcaster",
    "sequencer": "seqcharge seqcharges sequencer sequencercharge",
    "repeater": "repeater repeaterrifle rpt repeatergun",
    "thermal": "thermaldet thermaldets thermaldetonator thermaldetonators",
    "detonator": "rail railgun raildet raildetonator",
}
KINDS = {alias: kind for kind, names in ALIASES.items() for alias in names.split()}


def rack(points):
    """Fit the long axis from the sector footprint, including rotated alcoves."""
    if not 4 <= len(points) <= 64:
        return None
    floor = min(y for x, y, z in points)
    height = max(y for x, y, z in points) - floor
    if not 0.52 <= height <= 2.4:
        return None
    footprint = sorted(set((x, z) for x, y, z in points))
    best = math.inf
    result = None
    for i, (x, z) in enumerate(footprint):
        for a, b in footprint[i + 1:]:
            angle = math.atan2(b-z, a-x)
            c, s = math.cos(angle), math.sin(angle)
            u = [a*c+b*s for a, b in footprint]
            v = [b*c-a*s for a, b in footprint]
            width, depth = max(u)-min(u), max(v)-min(v)
            if width < depth or width*depth >= best:
                continue
            best = width*depth
            mid, back = (max(u)+min(u))/2, (max(v)+min(v))/2
            result = ([mid*c-back*s, floor, mid*s+back*c], -angle, width, depth, height)
    if result and 1.6 <= result[2] <= 14 and 0.25 <= result[3] <= 2.2:
        return result


def recover(text, scale):
    from jkl_to_godot import parse_jkl, jk_to_godot
    vertices = [jk_to_godot(*v, scale) for v in parse_jkl(text)[1]]
    section = ""
    sector = None
    remaining = 0
    corners = defaultdict(list)
    things = defaultdict(list)
    unknown = Counter()
    templates = dict(KINDS)
    for raw in text.splitlines():
        words = raw.partition("#")[0].lower().split()
        if not words:
            continue
        key = words[0]
        if key == "section:":
            section = "".join(words[1:])
            continue
        if section == "templates" and len(words) >= 2:
            # Some levels name the object differently from its item COG.
            for field in words[2:]:
                if field.startswith("class=") and field.endswith(".cog"):
                    script = re.sub(r"[^a-z0-9]", "", field[6:-4])
                    script = re.sub(r"^(item|pickup)", "", script)
                    if script in KINDS:
                        templates[re.sub(r"[^a-z0-9]", "", key)] = KINDS[script]
        if section == "sectors":
            if key == "sector":
                sector = int(words[1].rstrip(":"))
                remaining = 0
            elif key == "vertices":
                remaining = int(words[1])
            elif remaining and key.endswith(":"):
                corners[sector].append(vertices[int(words[1])])
                remaining -= 1
        if section != "things" or len(words) < 10 or not key.endswith(":"):
            continue
        template = re.sub(r"[^a-z0-9]", "", words[1])
        kind = templates.get(template) or KINDS.get(re.sub(r"^(item|pickup)", "", template))
        if not kind:
            unknown[words[1]] += 1
        else:
            pos = jk_to_godot(*map(float, words[3:6]), scale)
            things[int(words[9])].append((kind, pos))

    result = {"items": [], "racks": [], "unmapped": dict(unknown)}
    for sector, group in things.items():
        frame = rack(corners[sector]) if len(group) >= 2 else None
        if frame:
            result["racks"].append(frame)
        for kind, pos in group:
            result["items"].append([kind, pos, frame[0][1] if frame else None])
    return result


def write_pickups(text, scale=10.0, output=OUTPUT):
    data = recover(text, scale)
    counts = Counter(row[0] for row in data["items"])
    print("Oasis racks:", len(data["racks"]), "templates:", dict(counts))
    print("Other templates:", ", ".join(sorted(data["unmapped"])))
    if len(data["racks"]) < 2:
        print("Warning: fewer than two original racks detected. Check the template counts.")
    if not counts:
        raise ValueError("No m10 pickups recognized. Existing layout left intact.")
    output.parent.mkdir(parents=True, exist_ok=True)
    output.write_text(json.dumps(data, indent=2), encoding="utf-8")


def refresh(archive, output=OUTPUT, scale=10.0):
    """Refresh only the supply layout, leaving map meshes and audio alone."""
    from jkl_to_godot import read_gob_entries
    for name, data in read_gob_entries(archive).items():
        if name.split("/")[-1] == "m10.jkl":
            write_pickups(data.decode("latin1"), scale, output)
            return
    raise ValueError(f"No m10.jkl in {archive}")


if __name__ == "__main__":
    import argparse
    parser = argparse.ArgumentParser(description=refresh.__doc__)
    parser.add_argument("archive", type=Path, nargs="?",
                        default=Path("C:/Program Files (x86)/Steam/steamapps/common/Star Wars Jedi Knight/Episode/JK1MP.GOB"))
    parser.add_argument("--scale", type=float, default=10.0)
    args = parser.parse_args()
    try:
        refresh(args.archive, scale=args.scale)
    except (OSError, ValueError) as error:
        parser.error(str(error))
