# Oasis pickup placement

* Date 2026-12-18
* Dev Codex
* Branch `map/oasis-placement`

## Changes

* Recognize shieldrecharge and fullshield alongside supported guns, ammunition and medical supplies. Both use the shield model. Full shields refill to the existing 100 cap.
* Keep original coordinates in the local JSON. The host checks for a nearby wall and an open drop across a narrow ledge, moves the pickup toward the midpoint and preserves its height over the slope. Rack items bypass this correction.
* Supply types with no recognized original location keep generated placements. Death packs still drop where players die.

## How to try it

1. Update both peers. On the host run `python tools/oasis_stations.py` from the repository root. Pass the quoted path to Episode/JK1MP.GOB for a custom install. If the map was converted at a custom scale, supply the same --scale value.
2. Check the template counts and assets/models/maps/m10_pickups.json. Restart the match and inspect the curved ramp above the water, both racks and shield locations.

## Verification

The local archive was unavailable in the development workspace. Import tests use a synthetic GOB. Godot tests cover a rotated sloped ledge, original shelf coordinates, flat ground, shield collection and network replication. Confirm the exact bend visually on a machine with the original map.
