# Phase 8 Oasis optimization

* 2026-12-16 · Codex · `map/oasis-performance`

## Changes
* Combined rigid sconce housings and palm trunk sections. Grouped stones, flagstones and vegetation by mesh and bank section, keeping the individual lights and animated leaves. Removed collapsed rock triangles and unnecessary cylinder subdivisions.
* Indexed horizontal water triangles in a bounded grid per pool. Exact polygon, depth and roof checks remain. Wave directions and counts upload only when the list changes.
* Vertical water skips pool refraction. Dry rock skips moss noise and flat ground skips cliff streak noise.

## Benchmark
Godot 4.7.2 Compatibility on Mesa software rendering, synthetic 32 by 48 m pool, 768 triangles, 24 sconces, 14 palms. Compared with 1c160c7 using the same fixture and cameras.

| Metric | Before | After |
| --- | ---: | ---: |
| Overhead draw calls | 454 | 117 |
| Bank draw calls | 253 | 79 |
| Overhead primitives | 101708 | 89414 |
| Bank primitives | 89180 | 83456 |
| 2000 swim lookups, rendered run | 105 ms | 6.6 ms |

Both runs found 1882 water hits. These are sample measurements. Decoration setup time varied across runs, including a slower final run. No load time or hardware FPS gain established.

## How to try it
1. Pull main, open Godot and launch Canyon Oasis in Solo Practice with F5. Compare frame time and draw calls in Debugger → Monitors from the same ledge and bank.
2. Turn along the shoreline, check palm trunks and light fixtures, then dive to the floor and swim back to the surface.
3. Run `godot --script tools/benchmark_oasis.gd` for the synthetic cameras or add `--headless` for CPU and membership checks. Run `godot --headless --script tools/test_oasis_swimming.gd` for swim and wake regressions.

The local converted Canyon Oasis OBJ was unavailable here. The existing two-instance ObjectDB shutdown warning still appears in headless player tests.
