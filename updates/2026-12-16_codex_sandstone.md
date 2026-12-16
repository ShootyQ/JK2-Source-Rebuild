# Sandstone walkways

* **Date** 2026-12-16
* **Dev** Codex
* **Branch** `map/sandstone`

## What changed

The imported floor and cliff materials opt into world-aligned sandstone paving on level ledges. Rows vary in width and offset. Chipped corners, recessed joints and beveled normals catch side lighting. Individual stones vary in tone and roughness. The effect fades on slopes, near the lowest pool surface and at distance.

## How to try it

1. Pull main, open the project in Godot and press F5.
2. Select Canyon Oasis and start Solo Practice. Look down the high walkway above the pool, then approach the cliff in first person.
3. Check the transition to natural rock on vertical faces and wet sand at the lower bank.

## Verification and handoff

Godot 4.7.2 Compatibility rendered a temporary OBJ through the game importer from above and at walking height. A simulated waterline removed the paving. The mesh retained its original 64 triangles and static collision body. Test Cavern solo launch passed with the existing shutdown warning about two ObjectDB instances.

The effect uses shading only. Check the locally converted map for any flat natural shelves that should stay unpaved, since imported ledges can share cliff materials.
