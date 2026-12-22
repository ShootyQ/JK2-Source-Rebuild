# Laptop rendering pass

* **Date** 2026-12-22
* **Dev** Codex
* **Branch** `feat/oasis-concussion` (pending merge)

## Changes

* Settings cycles the 3D resolution through 100%, 85% and 70%. Existing profiles start at native resolution. HUD and menu resolution stay unchanged.
* Wall lamps share one surface with a vertex mask for the glowing core. The HUD retains its drawing commands while idle. Aiming, charging, speed streaks and Seeing continue to redraw.
* Reuse concussion projectile and plasma geometry. Both modes default to concuss5.wav. Local sound selection and weapon-script overrides still take priority.

## How to try it

1. Pull the feature branch and open Settings. Try 85%, then 70% on the same route. Restart to check persistence.
2. Run `godot --script tools/benchmark_oasis.gd` and repeat with ` -- --low` appended for 70%. Compare the same viewport and VSync settings.

## Measurements and limits

The synthetic shoreline fixture ran on Godot 4.7.2 Compatibility with llvmpipe at 1364 × 1024. Each view used eight warmup frames and 21 samples.

| View | Draws before → after | Original median | Native median | 70% median |
| --- | --- | --- | --- | --- |
| Overhead | 117 → 93 | 61.7 ms | 61.2 ms | 54.6 ms |
| Water level | 79 → 67 | 72.3 ms | 78.6 ms | 59.2 ms |

Native results were mixed. The fixture excludes the locally imported arena, combat and HUD. Profile a full lap on integrated graphics next. Loading and Force tests reported objects still alive at shutdown.
