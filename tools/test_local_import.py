"""Run python tools/test_local_import.py without a game install."""
import json
from pathlib import Path
import struct
from tempfile import TemporaryDirectory
import unittest
from unittest.mock import MagicMock, patch

import check_repeater
import extract_jk_sounds as audio
import oasis_stations


def archive(path, files):
    body = bytearray()
    directory = bytearray()
    for name, content in files.items():
        directory.extend(struct.pack("<LL128s", 12 + len(body), len(content), name))
        body.extend(content)
    path.write_bytes(struct.pack("<4sLL", b"GOB ", 20, 12+len(body)) +
                     body + struct.pack("<L", len(files)) + directory)


class TestImport(unittest.TestCase):
    def test_repeater_filter(self):
        self.assertEqual(check_repeater.timing_lines("cog/kyle.cog", b"repeater\nsetfirewait(player, -1);"), [])
        self.assertEqual(check_repeater.timing_lines("cog/00_elev_switch.cog", b"repeat\nflex start_wait=0.25"), [])
        self.assertEqual(check_repeater.timing_lines("cog/weap_repeater.cog",
                         b"flex holsterwait local\nfirewait = 0.3;"), ["firewait = 0.3;"])

    def test_repeater_timing(self):
        data = b"flex fireRate=0.1 local # test\nActivateWeapon(player, fireRate, mode);"
        self.assertEqual(check_repeater.timing_lines("weap_repeater.cog", data),
                         ["flex firerate=0.1 local", "activateweapon(player, firerate, mode);"])
        self.assertEqual(check_repeater.timing_lines("weap_bow.cog", data), [])

    def test_concussion_binding(self):
        with TemporaryDirectory() as temp:
            source = Path(temp) / "Res2.gob"
            out = Path(temp) / "output"
            archive(source, {
                b"cog/weap_concrifle.cog": b"# sound fireSound2=bad.wav\nsound cue=safe.wav local\nFireProjectile(player, projectile2, cue, 0);",
                b"sound/safe.wav": b"audio",
            })
            audio.extract([source], out)
            catalog = json.loads((out / "library/catalog.json").read_text())
            self.assertEqual(catalog["concussion_secondary"], "safe.wav")
            self.assertEqual(len(catalog["files"]), 1)
            self.assertFalse(list(out.rglob("*.cog")))
        self.assertEqual(audio.secondary_cue(b"sound fireSound2=other.wav local"), "other.wav")
        self.assertIsNone(audio.secondary_cue(b"sound fireSound=primary.wav"))

    def test_mode_and_audition(self):
        with TemporaryDirectory() as temp:
            source = Path(temp) / "Res2.gob"
            out = Path(temp) / "output"
            archive(source, {
                b"cog/weap_09.cog": b"""sound first=concuss1.wav
sound other=sound/second.wav
if (mode == 0) { FireProjectile(player, shot, first, 0); }
else { FireProjectile(player, beam, other, 0); }""",
                b"sound/concuss1.wav": b"original",
                b"sound/second.wav": b"alternate",
            })
            player = MagicMock()
            with patch.dict("sys.modules", winsound=player), patch("builtins.input", side_effect=["r", "1"]):
                audio.extract([source], out, preview=True)
            library = out / "library"
            self.assertEqual(json.loads((library / "catalog.json").read_text())["concussion_secondary"], "second.wav")
            self.assertEqual(player.PlaySound.call_count, 4)
            self.assertEqual((library / "secondary.txt").read_text(), "concuss1.wav")
            self.assertEqual(len(list(library.glob("*.cog"))), 0)
        self.assertEqual(audio.secondary_cue(b"sound fx=blast.wav\nif (fireMode == 1) PlaySoundThing(fx, player, 1);"), "blast.wav")

    def test_rail_rack(self):
        level = """section: georesource
world vertices 4
0: 0 0 0
1: 0 0.5 0
2: 0.1 0.5 0.12
3: 0.1 0 0.12
section: sectors
sector 6
vertices 4
0: 0
1: 1
2: 2
3: 3
section: templates
custompack _powerup class=item_railcharge.cog
section: things
0: custompack item .05 .1 .03 0 0 0 6
1: railcharge item .05 .2 .03 0 0 0 6
2: railcharges item .05 .3 .03 0 0 0 6
3: railgun item .05 .4 .03 0 0 0 6
"""
        data = oasis_stations.recover(level, 10)
        self.assertEqual([row[0] for row in data["items"]], ["rail"]*3 + ["detonator"])
        self.assertAlmostEqual(data["racks"][0][2], 5.0)

    def test_medical(self):
        data = oasis_stations.recover("""section: things
0: +healthpack item .05 .1 .03 0 0 0 6
1: +bactatank item .05 .2 .03 0 0 0 7
""", 10)
        self.assertEqual([row[0] for row in data["items"]], ["health", "bacta"])
        self.assertFalse(data["racks"])

    def test_supply_refresh(self):
        names = "shieldrecharge fullshield healthpack bactatank crossbow concrifle rail railcharges strifle powercell energycell thermaldets bryar seqcharge repeater".split()
        level = "section: things\n" + "".join(
            f"{i}: +{name} item {i} 2 3 0 0 0 {i}\n" for i, name in enumerate(names))
        with TemporaryDirectory() as temp:
            source = Path(temp) / "JK1MP.GOB"
            output = Path(temp) / "items.json"
            archive(source, {b"jkl/M10.JKL": level.encode()})
            oasis_stations.refresh(source, output)
            rows = json.loads(output.read_text())["items"]
            self.assertEqual([row[0] for row in rows], [
                "shield", "fullshield", "health", "bacta", "crossbow", "concussion", "detonator",
                "rail", "rifle", "power", "energy", "thermal", "bryar", "sequencer", "repeater"])
            for i, row in enumerate(rows):
                self.assertEqual(row[1], [10*i, 30, -20])

    def test_combined(self):
        with TemporaryDirectory() as temp:
            root = Path(temp)
            out = root / "assets"
            (root / "episode").mkdir()
            (root / "Resource").mkdir()
            archive(root / "Resource/Res2.gob", {
                b"sound\\saberon.wav": b"first",
                b"misc\\hero.SND": b"jump sound\\jump.wav 0x10 0.5 # comment\n",
                b"../../jump.wav": b"jump",
            })
            jkl = """section: georesource
world vertices 4
0: 0 0 0.08
1: 0.5 0 0.08
2: 0.5 0.1 0.2
3: 0 0.1 0.2
section: sectors
Sector 5
vertices 4
0: 0
1: 1
2: 2
3: 3
section: things
World things 4
0: +powercell thing 0.05 0.05 .1 0 0 0 5
1: +repeater thing 0.15 0.05 .1 0 0 0 5
2: +energycell thing 0.25 0.05 .1 0 0 0 5
3: +strifle thing 0.35 0.05 .1 0 0 0 5
"""
            archive(root / "episode/JK1MP.GOB", {
                b"JKL\\M10.JKL": jkl.encode(),
                b"sound\\saberon.wav": b"second",
            })
            gobs = audio.collect_gobs(root)
            audio.extract(gobs, out, listing=True)
            self.assertFalse(out.exists())
            layout = root / "items.json"
            write = oasis_stations.write_pickups
            with patch.object(oasis_stations, "write_pickups", lambda text: write(text, output=layout)):
                audio.extract(gobs, out, oasis=True)
            data = json.loads(layout.read_text())
            self.assertEqual(data["items"][0], ["power", [0.5, 1, -0.5], 0.8])
            self.assertEqual([row[0] for row in data["items"]], ["power","repeater","energy","rifle"])
            self.assertEqual(data["racks"][0][2:4], [5, 1])
            self.assertEqual((out / "saber_on.wav").read_bytes(), b"first")
            catalog = json.loads((out / "library/catalog.json").read_text())
            self.assertEqual(len(catalog["files"]), 4)
            self.assertEqual(catalog["files"][1]["events"][0]["event"], "jump")
            self.assertFalse((root / "jump.wav").exists())


if __name__ == "__main__":
    unittest.main()
