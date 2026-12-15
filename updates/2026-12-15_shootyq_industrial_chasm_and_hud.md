# Update: Industrial Chasm Map + OG-Homage Dual-Dial HUD

* **Date:** 2026-12-15
* **Dev:** ShootyQ (+ Antigravity)
* **Branch:** `main` (merged)

## What Got Done (TL;DR)
* **Generated 6 full PBR texture sets** (`assets/materials/chasm/`: Albedo + Sobel Normal + Roughness) for curved canyon cliffs, brushed industrial steel, rusted catwalk grating, coffered ceiling, hazard stripes, and armored blast doors.
* **Built `scenes/maps/canyon_chasm.tscn` + `scripts/maps/canyon_chasm_detail.gd`** inspired directly by `docs/art_reference/canyon_oasis_chasm.png`:
  * Curved triplanar-mapped PBR canyon cliff drum + industrial ceiling with 8 recessed circular fixtures.
  * Upper brushed-steel walkway with glowing white-blue LED rail bars + recessed cliffside doorway alcove with blast door.
  * Lower rusted-grate catwalk with yellow/black hazard edges, warm amber floor light strips, and 3 amber-lit support pillars.
  * Deep cool-blue foggy industrial chasm pit below with glowing blue lower doorway headers + automatic fall-respawn zone.
  * ACES Filmic tonemapping, Glow/Bloom, cool chasm fog, and `ReflectionProbe`.
* **Built the OG-homage Dual-Dial HUD (`scenes/ui/jk_hud.tscn`, `scripts/ui/jk_hud.gd`):**
  * Bottom-left circular metallic Health (green/amber/red arc) + Shields (cyan arc) dial with numeric readouts and sleek horizontal bar extensions.
  * Bottom-right circular Force Mana (cyan/gold arc) + glowing Ammo/Saber digital counter.
  * Minimal top Jedi crest bracket + center 4-tick crosshair.
* **Added Map Selector** to the lobby (`scenes/main.tscn`, `scripts/main.gd`) defaulting to **Canyon Oasis — Industrial Chasm** (with **Test Cavern** also selectable).

## How to Try It
1. `git pull`
2. Open `project.godot` in Godot 4.3+ (Compatibility renderer).
3. Press **F5** → click **Solo Test** — you'll spawn right on the upper vista ledge overlooking the Industrial Chasm!

## Heads Up / What's Next
* **Good next tasks (zero conflict):**
  * Drop in **Meshy `.GLB`** weapon/prop models (Imperial Repeater viewmodel, saber hilt, crates/pipes) into `assets/models/`.
  * Build the **outdoor Canyon Oasis river canyon** (`scenes/maps/canyon_oasis.tscn`) with swimmable flowing water.
  * Start **Phase 2: Force Power Framework** (`scripts/force/`) or **Phase 3: Lightsaber Swings**.
