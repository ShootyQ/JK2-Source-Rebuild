# Water meets stone

* **Date** 2026-12-16
* **Dev** Codex
* **Branch** `map/wet-shore`

## What changed

Generated Oasis banks store distance from the curved shoreline in UV.x. This lets a narrow, moving wet edge dry out into sandy patches even on a level shelf. River stones and wet sand catch simulated turquoise reflections. Small pebbles use a seeded MultiMesh per bank with no collision.

## How to try it

1. Pull main and press F5 in Godot. Start Solo Practice in Canyon Oasis.
2. Look down from the walkway, then approach the reeds by the bottom pool. Compare the dry sand with the waterline as you turn.
3. Walk across the pebbles and swim out toward the waterfall.

## Verification and handoff

Godot 4.7.2 Compatibility rendered a temporary pool with the waterfall and a Test Cavern regression view. Bank distance and pebble generation passed on three pool sizes. The Test Cavern solo smoke test passed with its existing shutdown warning about two ObjectDB instances. Check lighting and performance on the locally converted Oasis. The two shore shader switches default off for unrelated rock surfaces.
