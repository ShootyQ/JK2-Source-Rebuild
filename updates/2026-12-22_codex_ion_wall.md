# Concussion wall coverage and sound

* **Date** 2026-12-22
* **Dev** Codex
* **Branch** `feat/oasis-concussion` (pending merge)

## Changes

The primary blast uses a 5.4 m visual radius. Both the core and the shockwave share a clipped terrain mesh. Damage still uses 4.5 m. Safety fire plays one clip at normal pitch. The audio importer checks local concussion COG files for explicit alternate sound bindings without copying or running scripts.

## How to try it

Close Godot, pull the branch and run `python tools\extract_jk_sounds.py "C:\Program Files (x86)\Steam\steamapps\common\Star Wars Jedi Knight"`. Look for the secondary cue report. Shoot a seam at an angle, then middle-click into open space.

## Verification and limits

Rendered adjoining angled surfaces with the Compatibility renderer. Headless tests cover geometry, audio selection, silent audio and firing. Python tests use fixture archives. The original installation is local-only. If the script uses an unsupported binding the importer reports the default concuss1.wav. Missing or silent audio can still use a synthetic fallback.
