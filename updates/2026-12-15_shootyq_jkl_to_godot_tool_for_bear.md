# Update: 1:1 JK Map Converter (`tools/jkl_to_godot.py`) — Note for Bear!

* **Date:** 2026-12-15
* **Dev:** ShootyQ (+ Antigravity)
* **Branch:** `main` (merged)

## Hey Bear — What Got Added
We added a standalone Python tool — **`tools/jkl_to_godot.py`** (pure Python 3, zero extra packages needed) — that converts **any original JK: DF2 `.JKL` or `.GOB` map** (including `JK1MP.GOB` Canyon Oasis *and* your own custom JED maps!) straight into a **1:1 Godot 4 playable scene**:

* **Exact 1:1 layout & scale:** Converts JK's Z-up coordinates (`1 JKU = 10 Godot meters`) to Godot's Y-up meters, skips invisible adjoins & skyboxes (so Godot's real sky and sun shine into open canyons!), and preserves every original `walkplayer` spawn point as a `Marker3D`.
* **Automatic collisions & PBR materials (`scripts/maps/auto_collision_map.gd`):** On load, it auto-generates exact Trimesh physics collisions for every wall/floor and maps original `.MAT` groups onto our Godot 4 PBR rock, metal, catwalk grate, blast door, and animated **`flowing_water.gdshader`** materials!
* **Easy to polish further:** The `.obj` is saved in `assets/models/maps/` grouped by original material name, so you can either tweak material slots right in Godot OR pull the `.obj` into Blender to bevel/smooth curved cliffs and re-export as `.glb`.

## How to Try It (1 Command!)
1. Pull latest (`git pull`) in the repo folder.
2. List maps inside `JK1MP.GOB`:
   ```bat
   python tools\jkl_to_godot.py "C:\Program Files (x86)\Steam\steamapps\common\Star Wars Jedi Knight\Episode\JK1MP.GOB" --list
   ```
3. Convert **Canyon Oasis** (or any map by name, or point directly at your own `.jkl` / `.gob`!):
   ```bat
   python tools\jkl_to_godot.py "C:\Program Files (x86)\Steam\steamapps\common\Star Wars Jedi Knight\Episode\JK1MP.GOB" --map oasis
   ```
4. Open the generated `scenes/maps/<map_name>.tscn` in Godot 4 (or add it to `MAPS` in `scripts/main.gd`) and hit **F5**!

## Heads Up / What's Next
* **IP note:** Don't commit raw LucasArts `.gob`/`.mat`/`.wav` files to the public repo—only commit your converted/remade Godot scenes and our custom PBR/Meshy assets.
* **Great next task for Bear:** Run `jkl_to_godot.py` on **Canyon Oasis** (and/or your custom cavern `.jkl`) to get the exact 1:1 layout into Godot, then start dressing it up with lighting, Meshy `.glb` props, or Blender smoothed cliffs!
