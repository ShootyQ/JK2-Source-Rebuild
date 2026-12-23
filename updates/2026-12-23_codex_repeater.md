# Repeater cadence and crossbow ricochets

2026-12-23 · Codex · feat/oasis-concussion · Pending merge

## Changes

The Repeater now uses physics ticks for server timing. Held middle mouse repeats triangular three-cell volleys. Crossbow secondary can reflect four times. Its charged shot still has zero reflections.

## Try it

Update both peers. Equip 0 and hold left mouse, then hold middle mouse. Equip 4 and fire middle mouse down a narrow corridor.

## Verification and handoff

Godot 4.7.2 on Linux, 120 physics steps at 60 Hz with tools/test_repeater_input.gd under X11. Primary went from 17 to 20 shots. Secondary went from one to six volleys. Crossbow, field weapons, ENet and Python import tests passed. The field test reported eight ObjectDB instances at exit on one run. The original archive is unavailable here. Run python tools/check_repeater.py with the installed game directory to inspect timing declarations without writing files. The 100 ms primary interval is the existing project target.
