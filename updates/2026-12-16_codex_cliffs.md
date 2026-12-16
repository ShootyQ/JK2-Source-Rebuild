# Cliff erosion

* **Date** 2026-12-16
* **Dev** Codex
* **Branch** `map/cliff-erosion`

## What changed

Three shared sandstone shelf shapes replace the flattened river rocks on high walls. Each has an undercut layer and an uneven cap. Shelves and sconce anchors follow the original wall triangles on slopes. The cliff shader bends the rock texture and shades vertical cracks and broken horizontal seams. Fine detail fades with distance.

## How to try it

1. Pull main, press F5 and start Solo Practice in Canyon Oasis.
2. Look across the pool at the cliffs, then walk up to a wall under a shelf. Check how the ridges catch side light as you move.
3. Inspect angled walls for floating or buried sconces and shelf edges.

## Verification and handoff

Godot 4.7.2 Compatibility rendered temporary vertical and sloped OBJ walls. Checks covered closed shelf meshes, nondegenerate triangles, mount positions and an unchanged solid mesh hash for the vertical fixture. Tunnel adaptation and Test Cavern solo launch passed. The solo smoke test retained the two-object shutdown warning.

The shelves are visual only. Recheck their placement against the locally converted map because the original triangles can differ from the smoothed walls. The changes apply to maps using the shared converter script.
