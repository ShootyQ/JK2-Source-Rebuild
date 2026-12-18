# Industrial intro and Oasis terrain

* Date 2026-12-18
* Dev Codex
* Branch `fix/oasis-fx`

## Changes

The Industrial PNG fades in for 0.60 seconds, holds for 1.35 and fades out for 0.65. The host measures the width of the ramp across tile seams at each pickup. Racks keep their imported positions. Rail and thermal marks follow nearby terrain triangles. An isolated loading viewport exercises the explosion and splash effects without damage or playback.

## How to try it

1. Let Godot import the PNG. Watch the intro or click to skip.
2. Start a fresh Canyon Oasis match. Walk from the high power cells down past the energy cells and check both edges of the path. Existing local imports work.
3. Fire the first rail round near a floor and wall junction. Compare frame time against later shots, then try a thermal near water.

## Verification and limits

Godot 4.7.2 passed test_blast_mark, test_oasis_interactions, test_rail and test_loading. The loading test still warns of two leaked objects at exit. A software OpenGL run showed the Industrial intro and scorch around a test corner and exercised warmup. The local m10 bend and laptop frame times remain unverified. Marks can extend to nearby surfaces through thin partitions.
