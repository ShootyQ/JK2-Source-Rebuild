# Upper wall switch and recessed arcs

2026-12-30 · Codex · feat/oasis-concussion · Pending merge

## Changes

Removed the pedestal and separate orange posts. The host now looks for a square above a flat metal landing and uses the deck side to orient the switch. A collision probe seats it outside the wall. E tests the exposed face. The host measures paired recess corners or scans for three gaps across the finished corridor. The arcs and damage share those endpoints.

## Try it

Reload Canyon Oasis and approach the square on the upper landing. Press E within 3.2 m to toggle all three sections. No conversion required. The host prints the switch coordinates and endpoints on success or a warning if the required landmarks are missing.

## Verification

Godot 4.7.2 Linux passed keyboard, synthetic two-level placement, wall occlusion, irregular recess spacing, collision scan, damage timing and ENet late-join tests. A generated OBJ also passed a clear line-of-sight check through the map loader. The actual local Canyon Oasis OBJ is needed to confirm in-map alignment.
