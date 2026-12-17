# Phase 8A and 8B — Oasis stations and local sound library

2026-12-17 · Codex · `feat/oasis-stations`

## Try it

Close Godot. From the repo root run the following with your own JK installation folder.

```bat
git pull --ff-only
python tools\extract_jk_sounds.py "C:\Program Files (x86)\Steam\steamapps\common\Star Wars Jedi Knight" --oasis
```

* Look for WAV and SND totals, at least two Oasis racks and counts for energy, power, rifle and rail. If the racks are missing, save the template counts and Other templates line for diagnosis. Existing default-scale m10 maps need no reconversion. For custom scale, run the original m10 converter again with your scale after extracting audio.
* Start Canyon Oasis. Inspect the power cell, rifle and energy shelf and the rail charge shelf. The Repeater and Rail Detonator slots remain empty. Try proximity collection and Force Pull. Ammo returns in 10 seconds and placed weapons in 20. These are adjustable playtest defaults. Health, shield and dropped weapon timers are unchanged.
* The host supplies item positions, trim dimensions and availability. Both PCs need the same code. Each player extracts their own sounds. Without a local layout on the host the old generated supplies remain available.
* Inspect assets/audio/jk/library/catalog.json for archive paths, raw variants, sound class events, alias matches and missing aliases. Use --list alone with the installation path for a read-only inventory. Only existing playback aliases are active. Review matches before Phase 8C.

## Verification

Synthetic GOB, SND and JKL tests cover both station types. Godot tests cover pickup behavior and ENet replication. Verify actual sector dimensions and templates against the retail install, which is absent from the cloud environment.
