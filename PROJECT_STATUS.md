# PROJECT STATUS — JK: DF2 Multiplayer (Godot 4)

> **AI & Human Rule #1:** Read this entire file before starting ANY task.
> Update the **Active Work** table when you start, and update the **Checklist + Handoff Log** before you commit/push.

**Engine:** Godot 4.3+ (GDScript, Compatibility Renderer — runs on integrated laptop GPUs)  
**Current Phase:** Phase 0 Complete → Ready for Phase 1  
**Build Health:** ✅ Starter project scaffolded (Host / Join / Solo Test + `test_cavern.tscn`)

---

## 1. Active Work & Conflict Guard (CHECK BEFORE STARTING!)

If a row is listed here, **DO NOT edit files in its "Do NOT Touch" column** until that branch is merged.

| Dev | Task | Branch | Files / Folders Being Edited | ⛔ Do NOT Touch / Wait On | Started |
| :--- | :--- | :--- | :--- | :--- | :--- |
| *(none)* | *Claim a task here before branching!* | — | — | — | — |

### Conflict-Avoidance Recommendations
When choosing your next task while your buddy is working:
* **If someone is editing `scripts/player/jk_player.gd` or `scenes/player/jk_player.tscn`:**
  * ⛔ Avoid refactoring player movement, camera, or input bindings.
  * ✅ Safe to work on: Maps (`scenes/maps/`), Shaders (`shaders/`), Meshy/Blender assets (`assets/`), HUD layout (`scenes/ui/`), or standalone tools (`tools/`).
* **If someone is editing `scripts/force/` (base Force framework):**
  * ⛔ Avoid adding individual Force powers until the base `ForcePower` API is merged.
  * ✅ Safe to work on: Weapons, Maps, Audio, Models, or Lobby UI.
* **If someone is editing `scripts/main.gd` or multiplayer RPCs:**
  * ⛔ Avoid changing player spawn/sync signatures.
  * ✅ Safe to work on: Single-scene maps, shaders, textures, or weapon/saber visuals.
* **Two people mapping at the same time:**
  * ✅ Always work in **separate `.tscn` map files** (e.g., `maps/canyon_oasis.tscn` vs `maps/bespin.tscn`). Never edit the same `.tscn` simultaneously!

---

## 2. Master Progress Checklist

Legend: `[x]` Done · `[/]` In Progress · `[ ]` Todo · `[!]` Blocked

### Phase 0 — Scaffold & Playable Prototype
- [x] Create AI-collab docs (`PROJECT_STATUS.md`, `AGENTS.md`, `ARCHITECTURE.md`, `ASSET_PIPELINE.md`, `README.md`)
- [x] Configure `project.godot` (Godot 4.3+, Compatibility renderer, JK keybindings)
- [x] Build ENet Multiplayer Host / Join / Solo Test lobby (`scenes/main.tscn`, `scripts/main.gd`)
- [x] Build `JKPlayer` prototype (fast movement, Force Jump, Force Speed, `F1` 1st/3rd-person toggle, glowing dynamic-light saber placeholder)
- [x] Build `test_cavern.tscn` with curved CSG archways, moody lighting, and animated running water (`shaders/flowing_water.gdshader`)
- [ ] Verify both devs can open `project.godot` in Godot 4.3+ and connect over LAN / IP

### Phase 1 — Authentic JK Feel, HUD & First Real Map
- [x] Classic JK dual-dial HUD — OG-homage circular Health/Shields & Force Mana/Ammo dials (`scenes/ui/jk_hud.tscn`)
- [x] Canyon Oasis — Industrial Chasm map with PBR Normal/Roughness maps, warm-vs-cool lighting, ACES bloom & chasm fog (`scenes/maps/canyon_chasm.tscn`)
- [x] Lobby map selector (`scenes/main.tscn`)
- [ ] Water swimming volume (`Area3D` buoyancy, underwater tint, water current push)
- [ ] Tune JK movement feel (strafe acceleration, air control, Force Jump fall-damage protection)
- [x] Build `tools/jkl_to_godot.py` importer (converts any `.JKL` or `.GOB` — including `JK1MP.GOB` Canyon Oasis & Bear's custom maps — into a 1:1 Godot 4 `.obj` + `.tscn` with auto-collision, PBR/water materials, and MP spawns)
- [ ] Interactive sliding blast door + animated red/green wall switch scene (`scenes/props/blast_door.tscn`)

### Phase 2 — Force Power Framework & Core 4 Powers
- [ ] Modular `ForcePower` resource + `ForceManager` (mana regen, Light/Dark/Neutral rank selector, MP sync)
- [ ] Force Jump (client-predicted high jump + hold-to-charge)
- [ ] Force Speed (client-predicted speed boost + FOV kick + trail)
- [ ] Force Push & Force Pull (physics impulse + player knockback + weapon disarm)
- [ ] Force Seeing (player/item highlight overlay)

### Phase 3 — Lightsaber Combat & Blaster Deflection
- [ ] Directional swings (left, right, overhead, combo) + swept blade hit detection
- [ ] Saber-vs-Saber clash / parry (sparks, knockback, clash sound)
- [ ] Blaster bolt auto-deflection back toward shooter
- [ ] 3rd-person saber animations + custom Meshy/Blender saber hilts & color picker

### Phase 4 — Full JK Weapon Arsenal + Meshy Assets
- [ ] Weapon base class (`WeaponBase`) + switching/ammo/respawn pickups
- [ ] Bryar Pistol & Stormtrooper E-11 Rifle (blaster bolts + dynamic light)
- [ ] Thermal Detonator & Sequencer Charge (tripmines)
- [ ] Wookiee Bowcaster & Imperial Repeater
- [ ] Rail Detonator & Concussion Rifle
- [ ] Drop-in Meshy `.GLB` weapon & character models (`assets/`)

### Phase 5 — Full Force Roster & Classic MP Modes
- [ ] Remaining Force powers (Heal, Protection, Absorb, Blinding, Grip, Lightning, Destruction, Deadly Sight)
- [ ] Game modes: Deathmatch (Jedi Training), Saber-Only, No-Force, Capture the Flag (CTF)
- [ ] Scoreboard, kill feed, respawn system, match timer/frag limit
- [ ] Classic map remakes (Canyon Oasis, Bespin Mining Station, Bear's custom maps)

---

## 3. Session Handoff Log

*(Newest entry at the top. Keep each entry to 3–5 concise bullets.)*

### 2026-12-15 — 1:1 `.JKL` / `.GOB` → Godot 4 Converter for Bear (Antigravity / ShootyQ)
* **Update note:** [`updates/2026-12-15_shootyq_jkl_to_godot_tool_for_bear.md`](updates/2026-12-15_shootyq_jkl_to_godot_tool_for_bear.md)
* **Done:** Built and tested `tools/jkl_to_godot.py` + `scripts/maps/auto_collision_map.gd` — converts any JK `.JKL` or `.GOB` (like `JK1MP.GOB` Canyon Oasis or Bear's JED maps) into a 1:1 Godot 4 `.obj` + `.tscn` with automatic Trimesh collision, PBR rock/metal/flowing-water mapping, and all original `walkplayer` spawn points.
* **Next up for Bear / ShootyQ:** Run `python tools\jkl_to_godot.py "...\JK1MP.GOB" --map oasis` locally to pull in the exact 1:1 Canyon Oasis layout, then dress it up with lighting and Meshy `.glb` props!

### 2026-12-15 — Industrial Chasm Map + OG-Homage Dual-Dial HUD (Antigravity / ShootyQ)
* **Update note:** [`updates/2026-12-15_shootyq_industrial_chasm_and_hud.md`](updates/2026-12-15_shootyq_industrial_chasm_and_hud.md)
* **Done:** Added 6 full PBR material sets (`assets/materials/chasm/`), built `scenes/maps/canyon_chasm.tscn` (curved cliffs, two-tier catwalks, glowing LED rail, amber/blue lighting, ACES bloom, chasm fog), built the OG-homage circular Dual-Dial HUD (`scenes/ui/jk_hud.tscn`), and added a lobby map selector.
* **Next up:** Playtest in Godot 4 (`git pull` → F5 → Solo Test), drop in Meshy `.GLB` weapon/prop models, or start swimmable water / Force powers.

### 2026-12-15 — Initial Godot 4 Scaffold (Antigravity / ShootyQ)
* **Done:** Created full repo documentation (`PROJECT_STATUS.md`, `AGENTS.md`, `ARCHITECTURE.md`, `ASSET_PIPELINE.md`, `README.md`) and a runnable Godot 4.3+ multiplayer starter project (`main.tscn`, `jk_player.tscn`, `test_cavern.tscn`, `flowing_water.gdshader`).
* **Not yet tested in Godot binary:** Needs first open & F5 playtest in Godot 4.3+ on Windows/macOS/Linux.
* **Recommended next tasks (can be done in parallel):**
  * Dev A: Open in Godot 4, press F5, test Solo + Host/Join, and tune movement/jump feel in `scripts/player/jk_player.gd`.
  * Dev B: Start dropping Meshy `.GLB` props/weapons into `assets/models/` or block out the first real map in `scenes/maps/`.
