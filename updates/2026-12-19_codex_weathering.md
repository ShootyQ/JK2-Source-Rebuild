# Oasis weathering and skyline

* Date 2026-12-19
* Dev Codex
* Branch `feat/oasis-weathering-vista` pending merge
* Baseline `1f98dd2` on `feat/oasis-contact-detail`

## Environment 3C–3E

* Eroded walls show irregular pale mineral seams, dark runoff and a broken salt line relative to the main pool height. The line uses elevation, so dry walls at the same height may also show deposits.
* Decks, trim, grates, rusted panels and doors retain their color, normal and roughness textures. The shader adds worn edges, oxidation and recessed joints. Doors keep their authored panel outlines.
* Two seeded mountain rings share vertices through the closing seam. The near ring has stepped mesas and the distant one has folded ridges. They total 33,024 triangles, cast no shadows and add no collision.

## Comparison

Matching Godot Compatibility fixture views show the baseline on the left and 3C–3E on the right.

![Skyline, catwalk and cliff comparisons](../docs/art_reference/weathering/comparison.jpg)

## How to try it

Open Canyon Oasis with the existing local map. Look toward the skyline from the top bridge, turn around to check the tower silhouette, then inspect the metal joints and follow the cliff down toward the pool.

## Verification

The sample OBJ retained solid face hash 523420161. Godot 4.7.2 passed test_oasis_vista, test_oasis_debris, test_stone_variants, test_stone_blend and test_oasis_swimming. The swimming test still reported two leaked objects at shutdown. The locally generated full arena was unavailable. Check skyline height and laptop frame times there during 3F.
