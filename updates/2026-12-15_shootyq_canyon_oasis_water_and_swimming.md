# Update: Canyon Oasis 1:1 Materials, Flowing Water & Swimming

- **Author:** ShootyQ (+ AI)
- **Date:** 2026-12-15
- **Area:** Maps / Shaders / Player Movement / HUD

## What Was Done
1. **1:1 Canyon Oasis (`m10.jkl`) Verified Playable** — Converted directly from `JK1MP.GOB` (`m10.jkl`) via `tools/jkl_to_godot.py`, loading natively in Godot 4.7 with zero `.import` issues.
2. **Upgraded World-Space Oasis Water Shader** (`shaders/flowing_water.gdshader`) — Multi-octave scrolling ripples, sky Fresnel reflections, sunlit caustic shimmer, automatic vertical **waterfall** mode with white-water foam, and double-sided rendering so it looks great from underwater too (Compatibility / OpenGL 3.3 safe).
3. **Full 3D Swimming & Underwater Atmosphere** (`scripts/player/jk_player.gd`, `scripts/ui/jk_hud.gd`):
   - Swim smoothly in 3D look direction (`WASD`), `Space` to swim up or breach/Force-Jump out onto ledges, `C`/`Ctrl` to dive.
   - Translucent teal underwater screen veil + `SWIMMING` HUD indicator when submerged.
4. **Exact Canyon Oasis Material Mapping + Mood Lighting** (`scripts/maps/auto_collision_map.gd`):
   - Splits solid geometry (`MapMesh` with Trimesh collision) from water (`WaterMesh` with no solid collision + auto-generated swimmable `Area3D` `WaterVolume`).
   - Maps all 18 Canyon Oasis `.MAT`s (`00twater2`, `00light1-3`, `14clif2a-c`, `14frock1-2`, `13fgril`, `00fdeck1`, `00fstud1`, `13wrust2`, `00_base4`, `00t_8`, `00tclin`, `00cglyf1`, `00wglyf2`) to distinct low-shimmer PBR & glowing emissive materials, plus clustered `OmniLight3D`s in lit tunnels.
5. **HUD Polish** — Fixed clipped top-right controls hint alignment and removed unused variable warning.

## Next Recommended Tasks (for ShootyQ or Bear)
- Lightsaber directional swings + hit detection (`scripts/player/jk_player.gd`)
- Bryar Pistol / Stormtrooper Rifle projectile weapon with right-dial ammo counter
- Force Push / Pull
