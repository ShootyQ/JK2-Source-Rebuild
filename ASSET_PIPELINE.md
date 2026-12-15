# ASSET_PIPELINE.md — Meshy, Blender, Maps & Shaders

## 1. Meshy `.GLB` → Godot 4 (Fastest Path)
Godot 4 imports **`.glb` (glTF 2.0)** natively with full PBR materials (Albedo, Normal, Roughness, Metallic, Emissive).

### Static Props (Rocks, Crates, Mining Rigs, Doors, Statues)
1. Generate model in **Meshy** (use Quad/Auto-Retopo, keep triangle count reasonable: **1k–8k tris** for props).
2. Download as **`.glb`**.
3. Drop the `.glb` directly into `assets/models/<category>/`.
4. In Godot: double-click the `.glb` → set **Physics → Shape Type** to `Trimesh` (for static architecture/rocks) or `Convex` (for movable props) → click **Reimport**.
5. Drag it straight into any map `.tscn`!

### Characters & Weapons (Quick Blender Cleanup)
* **Characters:** Download `.glb` or `.fbx` from Meshy → rig in **Blender** (or Mixamo → retarget in Blender) → export as **`.glb`** (glTF 2.0, include Animations & Skinning) → drop into `assets/models/characters/`.
* **Weapons (Viewmodels & Pickups):** Open Meshy `.glb` in Blender, center the grip/pivot at `(0, 0, 0)`, orient barrel along **`-Z`** (Godot forward), export `.glb` into `assets/models/weapons/`.

---

## 2. Maps & Curved Geometry
You have three great options in Godot 4—and you can mix them in the same map:
1. **Godot CSG (`CSGBox3D`, `CSGCylinder3D`, `CSGPolygon3D`):** Instant curved arches, domes, sloped tunnels, and cutouts right in the Godot editor (used in `scenes/maps/test_cavern.tscn`).
2. **Blender `.GLB` Rooms:** Sculpt organic caves, beveled hallways, and curved temple architecture in Blender and import as `.glb` with `Trimesh` collision.
3. **TrenchBroom + FuncGodot (Optional):** If you want classic JED / Quake / Hammer brush mapping, install **TrenchBroom** + the **FuncGodot** Godot add-on—exports `.map` directly into Godot scenes with entities and collisions.

---

## 3. Running Water & Custom Shaders
* Drop a `MeshInstance3D` (`PlaneMesh` with `subdivide_width/depth = 16`) and assign `shaders/flowing_water.gdshader`.
* Tweak `flow_direction`, `flow_speed`, `shallow_color`, `deep_color`, and `foam_amount` live in the Inspector!
* For swimmable water, pair it with an `Area3D` volume (Phase 1).
