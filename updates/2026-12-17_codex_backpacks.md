# Loot backpacks

* Date 2026-12-17
* Dev Codex
* Branch `feat/loot-packs`

## What changed

* Choose Outlander, Sparkle, Orbit, Reaper, Bubbles or Chomper on the character gear screen. Existing profiles use Outlander until edited.
* Death on Oasis drops owned blasters, energy, power cells, rail charges and thermal detonators even with the saber drawn. Personal sabers stay with their owners.
* The first player who can use any contents takes the pack by proximity or Force Pull. Any overflow is lost. Thermal detonators cap at ten. Packs expire after 25 seconds by default. The seventh simultaneous drop replaces the oldest.

## Playtest

1. Update both machines and let Godot import the six textures. Save Sparkle, reopen the editor and check the pink unicorn.
2. Host Oasis, collect ammunition and die holding a saber. Join before the pack expires to check late join.
3. Race to the pack or use Pull. Check the winner alone gains inventory. Leave another pack untouched to check expiry.

## Next

The six skins currently use vertical billboards. Replace the pickup visual with normalized GLBs once models are available. The Bacta artwork is for modeling only.
