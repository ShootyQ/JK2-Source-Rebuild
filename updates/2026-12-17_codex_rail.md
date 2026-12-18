# Rail Detonator and thermal belt

* Date 2026-12-17
* Dev Codex
* Branch `feat/rail`

## Changes

* Slot 5 uses railgun-2K.glb in both views and on racks. The yellow railcharge.glb flies straight. The existing triple pack still supplies three charges up to 30.
* Primary explodes on contact. Middle mouse sticks a charge to the surface or player it hits. The warning sounds one second before the blast. Both modes allow splash jumps and self damage. Walls block splash.
* Force Pull can disarm the launcher or collect it. Death packs include owned launchers and remaining charges. The detantator_belt.glb pickup adds up to three thermals, capped at ten.
* Existing imported Oasis launcher positions work without reimport. Missing supplies get generated positions. The local sound catalog provides launch, flight, attachment, warning, empty and explosion samples.

## Playtest

1. Pull on both PCs and let Godot import the two rail GLBs.
2. Select 5 and fire at a wall from a distance. Try jumping and firing down, then try middle mouse against a moving player. Check both views and the kill feed.
3. Collect a rail pack and a belt on Oasis. Check ammo, then disarm and reclaim the launcher.

## Tuning and limits

* As with the crossbow, players start with the weapon. Three starting shots, 0.8 s cooldown, 38 m/s speed, 3 s fuse after attachment, 100 direct damage and 5.5 m radius are playtest defaults. Exact original values have not been verified.
* A peer joining mid-flight can see the blast but does not receive an existing projectile snapshot. The shooter disconnecting removes their live shots.
* No additional weapon models were present for the repeater, concussion rifle or sequencer.
