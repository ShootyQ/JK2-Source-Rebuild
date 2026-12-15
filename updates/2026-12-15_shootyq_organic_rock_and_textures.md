# Update: 5 Distinct Oasis PBR Texture Sets + Organic Rock Sculpting Pass

- **Author:** ShootyQ (+ AI)
- **Date:** 2026-12-15
- **Area:** Materials / Shaders / Procedural Geometry
- **Backup Created:** Branch `backup/pre-organic-rock` & tag `v0.2-pre-organic-backup` (clean snapshot before organic rock sculpting).

## What Was Done
1. **5 Distinct Seamless Oasis PBR Texture Sets** (`assets/materials/oasis/`):
   - `canyon_cliff` (craggy red-ochre canyon rock)
   - `ochre_sandstone` (warm stratified ochre sandstone)
   - `canyon_sand` (wind-rippled desert sand for floors & slopes)
   - `wet_slate` (dark mossy wet slate for lower canyon cliffs)
   - `temple_stone` (carved ancient stone blocks for `00cglyf1` / `00wglyf2`)
2. **Multi-Texture Macro Blending** (`shaders/canyon_rock.gdshader`):
   - Blends primary rock + secondary alt rock across large organic macro noise patches (eliminating visible wallpaper repetition), plus real wind-rippled desert sand on flat ledges/slopes.
3. **Automatic Organic Rock Sculpting** (`scripts/maps/auto_collision_map.gd`):
   - Runs automatically on rock/cliff/slope surfaces (`clif`, `frock`, `rock`, `sand`) while keeping man-made steel decks, catwalks, light rails, and doorways 100% crisp.
   - Uniform 1-to-4 subdivision + boundary/metal/water vertex pinning (zero cracks or T-junctions) + 2-pass Laplacian corner rounding + 3D craggy rock displacement + smooth welded vertex normals.
   - Trimesh collision is generated from the sculpted mesh so player movement matches the organic slopes 1:1.
