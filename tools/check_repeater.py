"""Read timing declarations from local Repeater scripts without extracting files."""
import argparse
from pathlib import Path
import re

from extract_jk_sounds import collect_gobs, entries


def timing_lines(name, data):
    filename = name.replace("\\", "/").rsplit("/", 1)[-1].lower()
    if not re.fullmatch(r"weap_?(?:repeater|rept|5)\.cog", filename):
        return []
    code = data.decode("latin1").lower()
    lines = [line.partition("#")[0].strip() for line in code.splitlines()]
    return [line for line in lines if re.search(
        r"\b(?:activateweapon|setfirewait|changefirerate|setfirerate)\s*\(|"
        r"\b(?:flex|float|int)\s+\w*fire(?:rate|delay|wait|interval)|"
        r"\b\w*(?:firerate|firewait|firedelay)\w*\s*=", line)]


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("install", type=Path)
    args = parser.parse_args()
    found = False
    for gob in collect_gobs(args.install):
        for name, data in entries(gob):
            lines = timing_lines(name, data)
            if lines:
                found = True
                print(gob.name, name)
                print(*lines, sep="\n")
    if not found:
        parser.exit(1, "No matching weapon timing found. Check the game path.\n")
