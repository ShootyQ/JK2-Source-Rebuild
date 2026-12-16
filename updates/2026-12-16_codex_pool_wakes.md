# Phase 7 pool depth and wakes

* 2026-12-16 · Codex · `map/pool-wakes`

## Changes
* Converted pools now extend below the lowest map geometry. A shallow shelf under a triangle center could previously cut off the whole deep end. The footprint, raised passage and tunnel checks remain.
* Landings and breaches send out expanding rings with fading spray. Movement through the shallows or along the surface leaves a directional wake. Each map keeps up to ten live waves and uses existing player movement without new network messages.

## How to try it
1. Run `git pull`, open the project and press F5. Choose Canyon Oasis in Solo Practice.
2. Jump into the deep pool, hold C or Ctrl to reach the bed and follow the floor past a shelf. Check the swimming HUD stays on.
3. Rise with Space. Swim across the surface in third person, stop and watch the wake fade. Walk the bank by the plants and check that swimming ends.

## Verification
Run `godot --headless --script tools/test_oasis_swimming.gd` for the synthetic pools and wake checks. The converted Canyon Oasis OBJ is local to the developer machine, so verify the exact pool there.
