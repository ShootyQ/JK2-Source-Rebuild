# Six GLB loot backpacks

* Date 2026-12-18
* Dev Codex
* Branch `fix/pack-glbs`

## Changes

Outlander uses the regular backpack and Orbit uses the new droid pack. Chomper, Sparkle and Reaper each had two byte-identical files differing only in name capitalization. The six distinct GLBs including Bubbles now live under `assets/models/backpacks/` using the existing profile IDs.

The picker and death drops share the same 55 cm models. The loader centers the mesh on the rotation axis, including the small offset on Orbit. Existing saved profiles and the loot protocol are unchanged.

## How to try it

1. Pull and let Godot finish importing. Open the character editor and cycle through all six loot backpacks.
2. Save Orbit or Outlander, join a match, and check the rotating drop after a death. Collect it with touch or Pull.
3. Run `godot --headless --script tools/test_pickup_models.gd` to check model paths, materials, bounds and slot reuse.

## Handoff

Use one lowercase filename per pack ID. Windows treats filenames differing only by case as the same path. Keep the extracted import textures local.
