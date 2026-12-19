# Stone floors and walls

* Date 2026-12-19
* Dev Codex
* Branch `feat/stone-blend`
* Backup tag `backup/pre-material-blend-a52a1a1`

## First pass

Sand collects in an uneven band along the base of rising stone walls. It extends farther across paving than up a cliff and fades at the waterline. The dry deposit softens tile bevels and shine. Open drops, ceilings and metal surfaces are excluded.

## Godot comparison

The two images use the same test corner, materials, lighting and camera in the Compatibility renderer. The full Canyon Oasis OBJ is generated locally and was unavailable here.

| Before | After |
| --- | --- |
| ![Original stone corner](../docs/art_reference/stone_blend/before.jpg) | ![Blended stone corner](../docs/art_reference/stone_blend/after.jpg) |

## How to try it

1. Pull and reload Canyon Oasis. The runtime loader builds the blend from your existing OBJ.
2. Look along the inside of the curved ramp and compare the exposed ledge and wet shoreline.
3. For comparison, set the shader's `contact_dust` default to 0 locally. Its normal default is 0.9.

## Handoff

Run `godot --headless --script tools/test_stone_blend.gd` and `godot --headless --script tools/test_oasis_swimming.gd`. The sample's solid face hash matched the backup. Check actual map coverage and laptop load time in game. The mask requires matching edge endpoints, so a long edge meeting several shorter edges can miss a deposit.
