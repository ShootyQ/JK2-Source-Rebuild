# Phase 10 — Light Force visuals

* Date 2026-12-18
* Dev Codex
* Branch `feat/light-fx`

## Changes

Healing draws green and gold sparks toward the chest. Persuasion refracts the owner's third-person body and adds sparkles. Seeing reveals a cyan silhouette. Blinding fades in over 0.16 seconds and clears smoothly over the final 2.4 seconds. Reduced Flashes darkens the veil and dims Light effects at the same duration and veil opacity.

Absorb curls blue energy inward from the attacker's direction. Protection swirls green motes around the player and displays up to four overlapping impact rings. Combat values are unchanged.

## How to try it

1. Update both peers. Cast Healing while injured and switch to third person for Persuasion. Have the other player toggle Seeing.
2. Compare Blinding with Reduced Flashes off and on in Settings. Relaunch to verify the preference.
3. Cast Absorb and take a Lightning hit. Try Protection under rapid blaster fire and watch the rings spread from different directions.

## Handoff

Light, Dark, Neutral, targeting, action bar and ENet tests passed on Godot 4.7.2. Checked the effect shaders with software OpenGL. Laptop frame timing remains to be checked. Both peers need the new Absorb RPC. Phase 11 covers Dark visuals.
