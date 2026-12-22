# Plasma volume, sound selection and relief

* **Date** 2026-12-22
* **Dev** Codex
* **Branch** `feat/oasis-concussion` (pending merge)

## Changes

The primary blast combines the existing terrain effect with moving 3D plasma meshes. Damage and networking are unchanged. The loading mural now has a smaller profile looking toward the planet.

## How to try it

1. On Windows run `python tools\extract_jk_sounds.py "C:\Program Files (x86)\Steam\steamapps\common\Star Wars Jedi Knight" --preview-concussion` with Godot closed.
2. The importer examines script contents for mode-specific calls. Type a number to override the detected sound, R to replay or Enter to leave the current setting. The local choice in `assets/audio/jk/library/secondary.txt` takes priority on restart. Remove that file to resume automatic selection.
3. Fire slot 8 at an angled wall. Compare with middle mouse.

## Verification

Checked the loading overlay and angled impact renders. Godot rifle, blast, audio, loading and ENet tests passed. Loading reported two objects at shutdown. Python archive and preview tests use simulated archives and Windows playback. The local game recordings were unavailable for comparison.
