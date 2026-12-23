# Editor import recovery

* **Date** 2026-12-23
* **Dev** Codex
* **Branch** `feat/oasis-concussion` pending merge

## Changes

Godot tried to import a JPEG stored as canyon_oasis_chasm.png. The reference folder now has .gdignore. Gameplay loads the new models when constructing the hand or pickup visuals and shares their scenes. Simple visible shapes stand in if the local import is broken.

## How to try it

1. Close Godot. From the project folder run `python tools\import_godot.py`. Select the Godot 4 executable if prompted or pass its path as an argument.
2. The helper runs a headless import with verbose output in a temporary log. It disables parallel import for this run unless override.cfg already exists. It keeps the project cache, map and audio.
3. Open the editor after success. On failure, check the log path printed at startup. A successful headless import followed by an editor crash warrants collecting the graphical editor console log too.

## Verification

Godot 4.7.2 on Linux imported all three GLBs. The original reference image error was recoverable here. Verified the deferred loads in verbose output, the field weapon tests, and override cleanup after a failed command. The Windows editor crash has not been reproduced.
