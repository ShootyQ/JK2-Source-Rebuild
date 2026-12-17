# Ammo pickups and soundtrack

2026-12-17 · Codex · `feat/ammo-music`

## What changed

The tall Industrial Power Cell mesh represents energy, the four-cell carrier (model) represents power, and Tri Core represents rail charges. Each OBJ is centered and scaled to the old pickup size. The upload omitted texture maps and material libraries, so minimal MTL files support import and a shader paints the three finishes. Replace the material override if textured exports arrive.

## Playtest

1. Let Godot import the new assets. Listen for Destined for Greatness at the title screen.
2. Open Settings, mute Music, then re-enable it. Enter an arena and listen for Red Canyon Ruins. All arenas share this track for now.
3. Open pause settings. Mute Sound Effects and check that footsteps and blaster fire go quiet while music continues. Return to the lobby and restart to verify saved levels.
4. Visit the converted Oasis or m10 and collect each ammo type. No map reconversion or pickup logic changes are required.

## Verification

Use tools/test_loading.gd for looping tracks, transitions and player audio routing. Use tools/test_oasis_interactions.gd for pickup behavior. Check the final balance by ear on the target PC.
