# Sequencer placement

2026-12-23 · Codex · feat/oasis-concussion · Pending merge

## Changes

Level aim often missed every surface in reach and started a cooldown without placing anything. The server now checks the aimed surface first, then checks the floor ahead on a miss. Successful placement lowers the held charge briefly and confirms the mode on the HUD. Rejected placements preserve ammo and show the owner why placement failed.

## Try it

Collect Sequencers and press 9. Look ahead on level ground and left-click for a three-second timed charge. Aim directly at a nearby wall to mount one. Middle-click for proximity mode and move away before it arms after 1.5 seconds. The placer can trigger it.

## Verification

Godot 4.7.2 on Linux passed tools/test_field_weapons.gd and tools/test_force_network.gd headlessly, including overlap rejection on a remote client. With X11 and Mesa software rendering, tools/test_sequencer_input.gd passed slot selection, both mouse buttons and both detonations. The input test requires a display.
