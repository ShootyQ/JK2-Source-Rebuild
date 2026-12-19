# Canyon Oasis environment 3A and 3B

* Date 2026-12-19
* Dev Codex
* Branch `feat/oasis-contact-detail` pending merge
* Baseline `5bc885e` on `feat/oasis-texture-variation`

## Changes

The canyon shader uses the existing seam distances to shade inside corners and vary the width of sand pockets. Dry floor triangles along those seams support clusters of sandstone chips with feathered contact shadows. These are local shading effects, with no screen-space ambient occlusion pass.

The map builds up to 1,200 stones once, using a repeatable seed per edge. The rocks and shadows use spatially grouped MultiMeshes with a 32 m visibility range. They have no physics bodies. The existing terrain, water, pickup layout and clarity settings are unchanged.

## How to try it

Open Canyon Oasis and follow the curved ramp. Look for grit and stones beside the wall, with the center and drop edge clear. Check contact shading at the base of the cliff and near the waterline. No reimport of the original level is needed.

The same sample corner in Godot Compatibility appears below, with Phase 2 on the left and Phase 3 on the right.

![Sample corner comparison](../docs/art_reference/stone_blend/contact_detail.jpg)

## Checks and limits

The sample solid face hash stayed at 3025664957. Debris, stone blending, variants and swimming tests passed. Swimming reported two leaked objects at shutdown. Two split-ramp assertions at line 106 in test_oasis_interactions.gd failed with identical coordinates using both this loader and the Phase 2 loader. The full locally converted map and laptop performance still need a playtest. Placement depends on matching floor and wall edges in the source mesh.
