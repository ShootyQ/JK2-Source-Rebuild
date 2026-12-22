# Concussion Rifle and lower oasis

* **Date** 2026-12-22
* **Dev** Codex
* **Branch** `feat/oasis-concussion` (pending merge)

## What changed

* Slot 8 equips the rifle in both views. It shares power cells with the crossbow. Each shot costs four cells with an 800 ms cooldown.
* The local importer recognizes `concrifle`. Older layouts get a generated pickup. The weapon supports Force Pull, pickup respawn and pack recovery.
* The lower shoreline supports up to six date palms and 32 plants total, including Azure Fernblossoms. Their roots avoid pickups and the plants have no collision.

## How to try it

1. Refresh original pickup coordinates with `python tools\extract_jk_sounds.py "C:\Program Files (x86)\Steam\steamapps\common\Star Wars Jedi Knight" --oasis`.
2. Open the Godot project, enter Canyon Oasis and press 8. Left click near a wall for splash and knockback. Middle click for a focused direct hit.
3. Toggle V to check the hand fit and walk around the bottom pool.

## Verification

Godot 4.7.2 headless tests passed for the rifle, ENet, lower-bank placement, rail, crossbow and action bars. Python import tests passed. The broader interactions test still reports the two split-ramp failures recorded in earlier runs. The converted level and original audio library are local-only, so the final sightlines, grip alignment and sound cues need an in-game check.
