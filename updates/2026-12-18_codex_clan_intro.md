# UMD and Xycore startup cards

* Date 2026-12-18
* Dev Codex
* Branch `feat/clan-intro`

## Changes

Two transparent 1254 × 1254 PNG recreations replace the Industrial card in the startup sequence. Union of Miners & Drifters appears first and Xycore Mining Company follows. Each card fades in and out on black. The final curtain reveals the menu over 0.48 seconds.

## How to try it

Open the project and let the new PNGs import. Launch the game and wait about 5.2 seconds. Restart and skip either logo with a key, mouse, controller or touch. The menu should appear without activating the control under the pointer.

## Handoff

The sequence runs once per launch. Match loading and the menu soundtrack are unchanged. The parody logo stays outside the game. Run tools/test_loading.gd to check card order and skip behavior.
