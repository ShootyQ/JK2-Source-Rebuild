# Oasis wind and dry-bank swimming

* **Date** 2026-12-16
* **Dev** Codex
* **Branch** `map/oasis-wind`

## What changed

Folded leaves, trailing vines and palm crowns share a world-space breeze. Roots stay fixed. Each shoreline batches reeds and ferns separately and each palm draws one shared crown mesh. Plant placement is deterministic and decorative.

Pool boxes now report candidate areas to the player. Swimming checks the foot position against the visible water triangles every physics tick. Entry needs 0.65 m of depth, with exit below 0.32 m to avoid flicker. Solid ceilings separate dry passages from raised pools. The lower basin still allows swimming beneath a roof below the waterline when no water triangle is overhead.

## How to try it

1. Pull main, press F5 and launch Canyon Oasis in Solo Practice.
2. Follow the dry bank near the low passage. Check that walking and jumping work and the swimming HUD stays off.
3. Enter deeper water, swim through the roofed tunnel and return to land.
4. Check the reeds from across the pool and watch the vines and palm tips against the sky.

## Verification and handoff

Run `godot --headless --script tools/test_oasis_swimming.gd` after project import. All 14 checks passed. Godot 4.7.2 Compatibility rendered temporary bank, waterfall, palm and cliff fixtures. Test Cavern solo launch passed with the existing two-object shutdown warning.

Check the exact bank and tunnels on the local conversion. The roof test infers flooded passages from geometry, so a dry enclosed room entirely below the lower waterline may still need an explicit exclusion.
