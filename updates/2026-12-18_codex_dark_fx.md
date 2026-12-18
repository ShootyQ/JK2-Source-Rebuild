# Phase 11 — Dark Force visuals

* Date 2026-12-18
* Dev Codex
* Branch `feat/dark-fx`

## Changes

* Throw spins the visual model of an existing prop. Rock chips, cargo sparks and orange scrap sparks accompany impacts.
* Grip moves the victim's rig and adds two tightening bands. Interrupting the cast releases the rig immediately.
* Lightning arcs from the animated left fingers in third person and the left side of the view in first person. The pool reflects the latest strike.
* Destruction lights nearby surfaces during flight. Its shockwave throws spray and ripples when the impact is within three metres vertically of a mapped pool surface.
* Deadly Sight lights the caster's eyes and marks each target hit on the same server tick.

## How to try it

1. Pull the same commit on both machines before joining Canyon Oasis. Debris snapshots now carry a flag for tumbling.
2. Throw a piece of scrap, then Grip another player and let them interrupt the cast. Watch both screens during release.
3. Fire Lightning across the pool. Compare both camera modes and Reduced Flashes. Try Destruction against a wall by the water and against dry rock.
4. With two opponents in front, activate Deadly Sight. Move one behind cover and compare the next damage tick.

## Handoff

The four-light budget covers Dark effects across the scene. The water shader approximates the latest Lightning arc with a single segment. Check performance on laptop hardware during live play. Phase 12 covers third-person animation.
