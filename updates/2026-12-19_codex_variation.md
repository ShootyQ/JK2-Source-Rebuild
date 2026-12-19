# Canyon Oasis texture variation

* Date 2026-12-19
* Dev Codex
* Branch `feat/oasis-texture-variation` pending merge
* Baseline `b387432` on `fix/canyon-clarity`

## Changes

Each slab samples a different patch of grain using stable world coordinates. Weathering varies the polish and fills worn joints. Gentle displacement and larger patches vary cliff bedding and sandy ground. The shader retains the existing contact dust, shoreline and clarity settings.

## How to try it

Open Canyon Oasis, walk down the curved ramp and look along the opposite wall. Compare the slab faces, the joints near the wall and the direction of the rock layers. No map conversion is needed. [Optional color maps](../assets/materials/oasis/variants/README.md) can be added independently.

## Checks and limits

Godot Compatibility rendered matching close, elevated and wall views on a sample OBJ. The solid face hash remained 3025664957. Tests for stone variants, stone blending and swimming passed. Swimming still reports two leaked objects on shutdown. The full local map and laptop frame rate remain unverified.
