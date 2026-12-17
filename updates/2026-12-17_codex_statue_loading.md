# Statue loading screen and water effect warmup

* 2026-12-17 · Codex · `ui/statue-loading`

## Changes
* The new mural uses a Godot render of Carlson and Bear as the image reference. The map name, objectives, loading status and progress bar are drawn separately. Solo objectives are practice suggestions.
* Solo, host and join show the overlay until the map and player are ready. The bar uses threaded scene progress and milestones for terrain, water effects and spawning. Building a converted OBJ still runs on the main thread and can pause the bar.
* A private 64×64 viewport renders water particles and ripples behind the screen. Live effects share the warmed meshes and material variants. Each ripple retains its own animation and seed.
* In an isolated fresh Mesa software renderer cache test, first jump and water impact frames went from 386 and 736 ms to 14 and 12 ms respectively. The work moves to loading. Hardware timings will vary.

## How to try it
1. Pull, open Godot and wait for the new PNG to import. Press F5, choose Canyon Oasis and start Solo Practice.
2. Check the statues, title, objectives and fade. Compare the first jump into the pool and first water impact with repeat events.
3. Return to the menu and try a second map. For multiplayer select the same map on both machines, host and join.
4. Run `godot --script tools/test_loading.gd` for the two included maps. Add `--headless` for state checks without graphical warmup. Run `godot --headless --script tools/test_oasis_swimming.gd` for swim checks.

## Heads up
The converted Oasis OBJ and extracted splash WAV are local assets. Verify with those files on Windows. Existing Godot shutdown warnings about ObjectDB instances remain in test runs.
