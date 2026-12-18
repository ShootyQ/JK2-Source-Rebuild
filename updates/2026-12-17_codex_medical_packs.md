# Medical supplies and 3D loot

* Date 2026-12-17
* Dev Codex
* Branch `feat/medical-packs`

## Changes

* ChompPack, OctopusPack, SkullPack and UnicornPack map to Chomper, Bubbles, Reaper and Sparkle. Each stands 55 cm high. Outlander and Orbit retain the original art.
* The 45 cm field case heals up to 25 immediately. The 65 cm Bacta tank goes into inventory. Pick up to five, press B to heal up to 30 and check the remaining count near health. Unused tanks clear on respawn. The binding appears in Combat settings.
* The Oasis importer recognizes healthpack and bactatank. Existing local layouts use generated sites for missing types.

## Playtest

1. Update both peers and allow Godot to import the six root GLBs. Cycle the gear previews and save a model.
2. Die on Oasis and check the same pack rotates for both peers. Try collecting it with Force Pull.
3. Pick up Bacta, use it at full and reduced health, then respawn. Confirm the full-health attempt costs nothing.
4. Optionally rerun the sound extractor with the Steam folder and --oasis to refresh original medical placements.

## Verification

Headless checks cover mesh textures and dimensions, fallback previews, item reuse, pickup eligibility, healing, multiplayer and character saves. Visual lighting and the original sound mix need a live playtest.
