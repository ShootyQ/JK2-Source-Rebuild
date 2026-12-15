# Update: Classic Desert Oasis — Star Wars Wall Sconces, Natural Shoreline & Base Floor Polish

- **Author:** ShootyQ (+ AI)
- **Date:** 2026-12-15
- **Area:** Lighting / Shaders / Canyon Oasis Shoreline & Environment
- **Backup Snapshot:** Branch `backup/pre-organic-rock` & tag `v0.2-pre-organic-backup`

## Summary for Bear (How to Run This Locally!)
1. Pull the latest repo:
   ```bat
   git pull
   ```
2. Convert 1:1 **Canyon Oasis (`m10.jkl`)** from your Steam `JK1MP.GOB`:
   ```bat
   python tools\jkl_to_godot.py "C:\Program Files (x86)\Steam\steamapps\common\Star Wars Jedi Knight\Episode\JK1MP.GOB" --map m10.jkl --name canyon_oasis
   ```
3. Open `project.godot` in **Godot 4.3+** and press **F5 → Solo Test** (or Host/Join to playtest together!).

## What Was Done Since Last Update
1. **Star Wars Outpost Wall Sconces** (`scripts/maps/star_wars_lights.gd`, `scripts/maps/auto_collision_map.gd`):
   - Built classic Original Trilogy / Dark Forces II louvered wall sconces (gunmetal-bronze angled housing, top/bottom light-shield hoods, 3 horizontal slats over a warm golden-amber diffuser + warm `OmniLight3D`).
   - Mounted flush along canyon & corridor walls at player eye height (`1.8m–2.8m`), plus added an opposite-angle `CanyonBounceLight` and double-sided rock normal fix so shaded walls are never pitch black.
2. **Natural Eroded Canyon Rim & Zero-Clipping 360° Mountain Vista** (`scripts/maps/oasis_environment.gd`, `scripts/maps/auto_collision_map.gd`):
   - Top sky-border canyon rim vertices now undulate organically upward into a natural eroded sandstone ridge.
   - Mountain rings and palm groves sit strictly outside the arena's full diagonal radius (`diag_r * 1.08`), eliminating all corner clipping.
3. **Natural Oasis Shoreline & Rich Base Floor Texture** (`shaders/canyon_rock.gdshader`, `shaders/flowing_water.gdshader`, `scripts/maps/oasis_environment.gd`):
   - Replaced the flat glossy grey-blue wet floor with **textured damp golden river sand, river cobble stone, lush green oasis moss patches, and an animated lapping wet-sand tide band**.
   - Added soft edge feathering & animated lapping foam waves where the transparent refractive water meets the sandy bank.
   - Added `OasisEnvironmentBuilder.dress_shoreline(...)` — automatically dresses each water pool's perimeter with **smooth weathered river boulders, bank pebbles, and lush green oasis reed/fern tufts** to break up the 1997 straight rectangular pool edges!
4. **Updated `PROJECT_STATUS.md`** with Phase 1 progress and handoff notes.

## Ready for Next Tasks (Pick One!)
- **Phase 2:** Force Push / Pull + Force Manager framework (`scripts/force/`)
- **Phase 3:** Lightsaber directional swings + blade trail + clash sparks (`scripts/player/jk_player.gd`)
- **Phase 4:** Bryar Pistol / E-11 Blaster + working right-dial ammo counter + Meshy `.GLB` weapon models
- **Phase 0/1:** First LAN / IP multiplayer playtest session together on Canyon Oasis!
