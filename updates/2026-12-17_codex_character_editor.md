# Character configurations and Force rank

* 2026-12-17 · Codex · `ui/character-editor`

## Changes
* Choose Character opens a local roster with a separate public in-game name. New, Edit, Remove and Done manage saved configurations in `user://characters.json`. The last setup cannot be removed.
* Rank 0–8 gives 50 Force, 0.5 Force per second and three stars per rank. The two starter profiles use Learner to preserve 100 maximum Force. New profiles start at Initiate. Force Powers previews the budget and categories only.
* Model and saber can be mixed independently. The editor renders the actual assets in separate preview viewports. Both background paintings are in `assets/ui`.
* The host validates and replicates the submitted public name, model, saber and rank through a custom MultiplayerSpawner callback. Configuration names remain private. Both peers need the updated build.

## How to try it
1. Pull and let Godot import the two PNGs. Press F5 and select Choose Character. Set an in-game name.
2. Pick New, enter a private configuration name and cycle ranks. Select Next and use the arrows to mix a model and saber. Review Force Powers, go Back, Save and select Done.
3. Restart and check the saved selection. Host and join the same map with different profiles. Check the scoreboard with Tab, switch perspective with F1 and check Force on the HUD.
4. Run `godot --headless --script tools/test_characters.gd` and `godot --headless --script tools/test_loading.gd`.

## Heads up
Star allocation and new powers are deferred. Rank currently controls the resource pool for existing movement abilities. Headless player tests continue to report the ObjectDB shutdown warning.
