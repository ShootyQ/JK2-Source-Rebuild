# Canyon Oasis supply and menu audio audit

2026-12-30 · Codex · feat/oasis-concussion · Pending merge

## Supplies

Godot loaded the supplied Canyon Oasis mesh and generated 21 pickups across all 15 supported supply types. Every pickup instance had a mesh. The existing map and any local placement data stay in place.

Weapons, the thermal belt, Sequencer stack, rail ammo, both cell types, health and Bacta have model assets. The six backpack models are used for player drops. Shields still use procedural models. The new full shield uses gold bands to distinguish it from the blue standard shield. Generated supplies include one full shield when the map layout omits it.

## Menu audio

The supplied sound catalog lists `beep1.wav` and `lgclick1.wav`, the existing highlight and confirm cues. The catalog alone does not establish the original game's exact menu bindings. With the corresponding local WAVs available, the menu loads them through the existing importer. Without the WAVs, the game plays its built-in effects.

Opening the arena picker is silent. Navigating its choices with the keyboard plays the highlight, and committing a choice plays a single confirmation. Character roster selections now play the same confirmation as buttons.

## Verification

The menu signal test passed with the built-in effects. A test on the supplied map confirmed all 15 generated supply types and their meshes. The interaction suite still flags two known offsets on its synthetic split ramp. The uploaded catalog did not include a sound archive or the original map's entity list.
