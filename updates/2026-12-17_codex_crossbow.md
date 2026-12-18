# Crossbow and secondary fire

* Date 2026-12-17
* Dev Codex
* Branch `feat/crossbow`

## What changed

The Meshy Orbital Crossbow OBJ now uses a procedural metal finish. It appears in both camera modes and as a rotating Oasis pickup. Existing layouts get a generated pickup. Running the local Oasis importer again can recover crossbow positions from original templates.

## How to try it

1. Pull the same build on both computers. Select 4 or use the wheel. Each life starts with 24 power cells.
2. Tap primary for one bolt. Hold for 0.35 or 0.70 seconds and release for three or five if you have enough cells. The HUD displays the count. Each bolt costs one cell and deals 40 damage before defenses.
3. Click the middle button for a single bolt that can bounce twice off static surfaces. Right-click still aims. With an active saber the middle button performs a wider 90-damage swing with 0.9 seconds of recovery. Rebind both new inputs in Settings.
4. Disarm a player with Pull, recover the weapon from a pickup or backpack, and compare ammo after respawn.

## Follow-up

Damage, timing, starting ammo and bounce count are initial tuning choices. Check alignment and sound levels in a live game. The heavier swing reuses the existing slash animation. The concussion rifle remains a future weapon.
