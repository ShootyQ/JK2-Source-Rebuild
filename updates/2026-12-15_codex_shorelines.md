# Natural pool and stream edges

* **Date** 2026-12-15
* **Dev** Codex
* **Branch** `map/natural-shores`

## What changed

Imported water and the Test Cavern stream share the waterfall channel's ripples and glints. Depth controls the turquoise tint and the foam breaks up at the shore. The lower oasis and Test Cavern now use rounded banks with uneven slopes. Oasis rocks and reeds follow the new contour.

## How to try it

1. Pull main, open the project in Godot and press F5.
2. Start Solo Test in Canyon Oasis. Look upstream from the reeds, then walk around the pool and swim across it.
3. Select Test Cavern in a fresh run and follow the stream through the arch.

## Verification

Godot 4.7.2 rendered the Test Cavern stream and a temporary rectangular pool connected to the waterfall. The new banks are visual meshes. The original collision and swimming volumes still govern movement. Check how the banks meet the terrain on the locally converted Canyon Oasis map.
