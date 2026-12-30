# PROJECT STATUS — JK: DF2 Multiplayer (Godot 4)

> **AI & Human Rule #1:** Read this entire file before starting ANY task.
> Update the **Active Work** table when you start, and update the **Checklist + Handoff Log** before you commit/push.

**Engine:** Godot 4.3+ (tested on 4.7.2, GDScript, Compatibility Renderer — runs smoothly on integrated Intel UHD laptops)  
**Current Phase:** Phase 1 Nearly Complete → Ready for Phase 2/3 (Combat & Force Powers)  
**Build Health:** ✅ 1:1 Canyon Oasis (`m10.jkl`) playable with refractive water, 3D swimming, organic sculpted rock, 360° mountain vista, Star Wars wall sconces, and Dual-Dial HUD!

---

## 1. Active Work & Conflict Guard (CHECK BEFORE STARTING!)

If a row is listed here, **DO NOT edit files in its "Do NOT Touch" column** until that branch is merged.

| Dev | Task | Branch | Files / Folders Being Edited | ⛔ Do NOT Touch / Wait On | Started |
| :--- | :--- | :--- | :--- | :--- | :--- |
| Codex | Canyon clarity | fix/canyon-clarity | project.godot, auto_collision_map.gd, canyon_rock and desert_sky shaders | Oasis atmosphere and filtering | 2026-12-19 |
| Codex | Stone and sand variation | feat/oasis-texture-variation | canyon_rock.gdshader, auto_collision_map.gd, material tests | Stone variation masks and material bindings | 2026-12-19 |
| Codex | Environment 3A and 3B | feat/oasis-contact-detail | Oasis terrain detail, canyon shader, tests | Contact shading and debris | 2026-12-19 |
| Codex | Environment 3C–3E | feat/oasis-weathering-vista | Canyon weathering, industrial surfaces, distant mountains | Weathering, metal materials and skyline | 2026-12-19 |
| Codex | Concussion rifle and basin flora | feat/oasis-concussion | Player, weapons, pickups, HUD, shoreline, tests | Rifle, 3D blast and secondary audio lookup | 2026-12-22 |
| Codex | Intro and loading art | feat/oasis-concussion | assets/ui/umd.png, assets/ui/statues.png | Intro and loading PNGs | 2026-12-22 |
| Codex | Laptop performance pass | feat/oasis-concussion | Settings, sconces, canyon shader, audio and benchmark | Graphics settings and draw call tests | 2026-12-22 |
| Codex | Sequencer and rail models | feat/oasis-concussion | Weapon visuals, slot 9, supply layout, tests | Sequencer deployment and pickups | 2026-12-22 |
| Codex | Windows import recovery | feat/oasis-concussion | Import settings and diagnostics | Editor import | 2026-12-23 |
| Codex | Sequencer input and deployment | feat/oasis-concussion | field_weapons.gd and tests | Sequencer placement logic | 2026-12-23 |
| Codex | Repeater cadence, original timing check and crossbow ricochets | feat/oasis-concussion | Weapon firing and tests | Repeater timing and bounce counts | 2026-12-23 |
| Codex | Ramp electricity and uploaded OBJ verification | feat/oasis-concussion | Oasis interactions, arc effects and tests | Ramp trap | 2026-12-30 |
| Codex | Cruise-ship-scale flyover | feat/oasis-concussion | oasis_vista_features.gd and ship GLB | Canyon sky traffic | 2026-12-30 |
| Codex | Pickup coverage and menu cues | feat/oasis-concussion | Oasis pickup layout and visuals, menu audio and bindings | Supply fallback and menu sound behavior | 2026-12-30 |
| Codex | CMD menu cue preview | feat/oasis-concussion | tools/extract_jk_sounds.py | Local menu audition flag | 2026-12-30 |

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
- [x] Lobby map selector (`scenes/main.tscn`) — auto-discovers all `scenes/maps/*.tscn` files
- [x] Water swimming volumes (`Area3D` per-pool 3D swimming, surface breach/Force-Jump, splash particles, underwater HUD tint, real screen-space refractive water shader with depth clarity & shoreline foam)
- [x] Shared current detail for imported water and Test Cavern, with rounded and uneven banks along the lower oasis and cavern stream
- [x] Phase 1 cinematic water with distance filtering, depth tint, simulated reflections and shoreline foam
- [x] Phase 2 sandstone walkways with worn edges and light-responsive relief on raised ledges
- [x] Phase 3 shoreline shading with wet edges, simulated reflected light and river pebbles
- [x] Phase 4 golden-hour light, cooler shadows, haze, lit dust and mist, and smooth tunnel adaptation
- [x] Phase 5 sandstone outcrops, eroded beds and irregular cliff fractures
- [x] Phase 6 foliage and wind, plus dry-bank swimming regression tests
- [x] Phase 7 full-depth pools, splash rings and swimming wakes
- [x] Phase 8 batched shoreline, palms and lighting fixtures, indexed swimming and shader optimization
- [x] Laptop pass with selectable 3D resolution, lamp batching, HUD caching and frame timings
- [x] Headless editor import recovery and deferred field weapon models
- [x] Phase 8B Carlson and Bear statue loading screen, map transition and water effect warmup
- [x] Refine both statue portraits from photo references
- [x] Layered cliff waterfall, soft impact spray and a shallow outflow into the imported pool
- [ ] Tune JK movement feel (strafe acceleration, air control, Force Jump fall-damage protection)
- [x] Build `tools/jkl_to_godot.py` importer (converts any `.JKL` or `.GOB` — including `JK1MP.GOB` `m10.jkl` Canyon Oasis & Bear's custom maps — into a 1:1 Godot 4 `.obj` + `.tscn` with auto-collision, 5-texture Oasis PBR mapping, organic rock sculpting, 360° desert mountain vista + palms, Star Wars louvered wall sconces, and natural shoreline dressing)
- [x] Blend sand along shared stone floor and wall edges, including sloped ramps
- [x] Reduce canyon haze and improve floor detail with native rendering and 8× anisotropic filtering.
- [x] Vary sandstone grain, worn joints, cliff bedding and sand patches with optional color maps.
- [x] Environment 3A–3B — shade inside corners and scatter dry stone chips with soft contact shadows.
- [x] Environment 3C–3E — mineral deposits, industrial wear, layered mesas and distant ridges.
- [ ] Interactive sliding blast door + animated red/green wall switch scene (`scenes/props/blast_door.tscn`)

### Phase 2 — Force Power Framework & Core 4 Powers
- [x] Publish [15-phase Force roadmap](docs/force_powers.md)
- [x] Force roadmap phase 1 — host cast checks, energy, effects and owner impulses
- [x] Character configuration editor, persistent in-game name and independent model and saber presets
- [x] Rank-based Force pool, regeneration and star budget with Force Powers preview
- [x] Individual illustrated icons for all twelve Force powers
- [x] Force roadmap phase 2 — alignment, refundable stars, rank warnings and automatic bonuses
- [x] Force roadmap phase 3 — hold to target, animated rings and host lock validation
- [x] Force roadmap phase 4 — Neutral movement, impacts, disarm and Seeing
- [x] Force roadmap phase 5 — Light mechanics, concealment, blind attacks and bolt deflection
- [x] Force roadmap phase 6 — Dark mechanics and projectile collisions (Sight cadence provisional)
- [x] Force roadmap phase 7 — Oasis debris, supplies, dropped blasters, switches and multiplayer state
- [x] Server-controlled three-section ramp trap with a rebindable switch
- [x] Upper landing wall control and recessed ramp discharges
- [x] Verified the upper switch and three ramp crossings on the local m10 OBJ
- [x] Replace placeholder flyovers with a cruise-ship-scale warship
- [x] Audit generated supply visuals, add full shield and separate arena picker highlight from confirmation
- [x] Preview local menu sound candidates in Windows CMD
- [x] Force roadmap phase 8 — Force and inventory bars, active timers and direct shortcuts
- [x] Force roadmap phase 9 — Jump, Speed, Pull and Seeing visuals
- [x] Force roadmap phase 10 — Light visuals and Reduced Flashes
- [x] Force roadmap phase 11 — Dark visuals, debris impacts and water reflections
- [x] Meshy ammo pickups, looping menu and arena music, independent sound controls
- [x] Phase 8A/B — import m10 supply racks, animate pickups and catalog local WAV/SND files
- [x] Phase 8C.1 and 8C.3 — catalog-backed weapons, sabers and surface-aware movement
- [x] Phases 8C.2, 8C.4 and 8D — Force, supplies, player feedback and spatial audio
- [x] Six character backpack styles and first-claim multiplayer loot drops on Oasis
- [x] Six textured GLB pack styles, field medic case and carryable Bacta tanks
- [x] Remove extra blank line at end of player script
- [x] Separate ordinary running and jumping from Force casting
- [ ] Modular `ForcePower` resource + `ForceManager` (mana regen, Light/Dark/Neutral rank selector, MP sync)
- [x] Force Jump (client-predicted high jump + hold-to-charge)
- [/] Force Speed (client-predicted speed boost + FOV kick + trail)
- [/] Force Pull disarms blasters. Map interactions follow in phase 7.
- [/] Force Seeing (player/item highlight overlay)

### Phase 3 — Lightsaber Combat & Blaster Deflection
- [ ] Directional swings (left, right, overhead, combo) + swept blade hit detection
- [ ] Saber-vs-Saber clash / parry (sparks, knockback, clash sound)
- [ ] Blaster bolt auto-deflection back toward shooter
- [ ] 3rd-person saber animations + custom Meshy/Blender saber hilts & color picker

### Phase 4 — Full JK Weapon Arsenal + Meshy Assets
- [ ] Weapon base class (`WeaponBase`) + switching/ammo/respawn pickups
- [ ] Bryar Pistol & Stormtrooper E-11 Rifle (blaster bolts + dynamic light)
- [x] Thermal Detonator & Sequencer Charge (tripmines)
- [x] Sequencer floor placement, hand motion and owner feedback
- [x] Crossbow (slot 4), charged spread and secondary fire binding with heavy saber swing
- [x] Continuous charge audio and ricochets on CSG arena walls
- [x] Imperial Repeater (0), automatic and three-bolt modes
- [x] Held Repeater volleys, physics timing and four crossbow ricochets
- [x] Repeater base intervals verified against supplied weapon timing
- [x] Rail Detonator (slot 5), impact and sticky charges, rack and thermal belt pickups
- [x] Concussion Rifle
- [ ] Drop-in Meshy `.GLB` weapon & character models (`assets/`)

### Phase 5 — Full Force Roster & Classic MP Modes
- [ ] Remaining Force powers (Heal, Protection, Absorb, Blinding, Grip, Lightning, Destruction, Deadly Sight)
- [ ] Game modes: Deathmatch (Jedi Training), Saber-Only, No-Force, Capture the Flag (CTF)
- [ ] Scoreboard, kill feed, respawn system, match timer/frag limit
- [ ] Classic map remakes (Canyon Oasis, Bespin Mining Station, Bear's custom maps)

---

## 3. Session Handoff Log

*(Newest entry at the top. Keep each entry to 3–5 concise bullets.)*

### 2026-12-30 — Menu sound preview (Codex)

* Listen to local menu cue candidates in Windows CMD. [Preview instructions](updates/2026-12-30_codex_menu_preview.md)

### 2026-12-30 — Supply and menu audio audit (Codex)

* Added the full shield to generated supplies and fixed arena picker confirmation. [Coverage and verification](updates/2026-12-30_codex_pickup_audit.md)

### 2026-12-30 — Canyon Oasis warship (Codex)

* A 340-meter ship circles above the skyline. [Model and playtest notes](updates/2026-12-30_codex_warship.md)

### 2026-12-30 — Verified Canyon Oasis grid (Codex)

* Matched the switch bezel and all six openings to the original deck. [Tests and controls](updates/2026-12-30_codex_m10_grid.md)

### 2026-12-30 — Upper wall control (Codex)

* Removed the freestanding console and added opening measurements. [Controls and verification](updates/2026-12-30_codex_wall_grid.md)

### 2026-12-30 — Visible ramp console (Codex)

* The console now stands on the upper left edge looking downhill, even without a matching wall panel. [Tests and details](updates/2026-12-30_codex_ramp_console.md)

### 2026-12-30 — Canyon Oasis ramp grid (Codex)

* Toggle the upper wall control with E. Three synchronized arcs fire once per second.
* [Placement detection, tests and remaining map check](updates/2026-12-30_codex_ramp_grid.md)

### 2026-12-23 — Repeater timing (Codex)

* Verified 30 singles or 10 triple volleys per three seconds. [Timing and tests](updates/2026-12-23_codex_repeater_timing.md)

### 2026-12-23 — Repeater and crossbow (Codex)

* Verified ten primary shots per second in simulation and continuous three-bolt secondary volleys.
* Crossbow secondary now reflects four times. [Testing and original timing check](updates/2026-12-23_codex_repeater.md)

### 2026-12-23 — Sequencer placement (Codex)

* Level aim places a charge on reachable ground ahead. Direct wall placement still works.
* The HUD confirms the mode or explains a rejected placement.
* [Controls and tests](updates/2026-12-23_codex_sequencer.md)

### 2026-12-23 — Editor import recovery (Codex)

* [Windows recovery and validation](updates/2026-12-23_codex_import.md)
* Skip reference art and defer Sequencer and Repeater scene loading until gameplay.
* Capture the Windows editor log if startup still fails.

### 2026-12-22 — Sequencer and Imperial Repeater (Codex)

* [Controls, pickup refresh and tests](updates/2026-12-22_codex_field_weapons.md)
* Slots 9 and 0 use the new GLBs. The original Rail Detonator remains on 5.
* Refresh the local supply layout for original Sequencer sites.

### 2026-12-22 — Laptop rendering pass (Codex)

* [Benchmark and test steps](updates/2026-12-22_codex_performance.md)
* Saved render scale, fewer lamp draws, idle HUD caching and shared blast meshes.
* Check native and reduced resolution on the full locally imported arena.

### 2026-12-22 — Plasma volume, secondary selection and mural (Codex)

* [Sound selection and tests](updates/2026-12-22_codex_ion_volume.md)
* Seven moving plasma lobes and a 3D shell expand from the surface.
* Updated the small right-hand relief and added Windows audio preview.
### 2026-12-22 — Startup and loading art (Codex)

* [Art and verification notes](updates/2026-12-22_codex_intro_art.md)
* Both pickaxes sit behind the raised gauntlet.
* A distinct bronze portrait replaces the repeated figure above the loading title.

### 2026-12-22 — Ion wall coverage and original cue (Codex)

* [Refresh instructions and checks](updates/2026-12-22_codex_ion_wall.md)
* Increased visual radius 20% and wrapped both layers across indexed map faces.
* Safety fire uses a single voice with optional local weapon-script lookup.

### 2026-12-22 — Safety fire audio (Codex)

* [Playback and test notes](updates/2026-12-22_codex_safety_audio.md)
* Secondary fire now layers a pressure sweep with the local recording.
* Audio tests capture the SFX output with a silent WAV.

### 2026-12-22 — Concussion effects (Codex)

* [Visuals and tests](updates/2026-12-22_codex_ion.md)
* Primary fire creates a surface-aligned blue shock front. Safety fire emits six pressure rings.
* Both peers need the new shot message format.

### 2026-12-22 — Concussion audio (Codex)

* [Audio notes](updates/2026-12-22_codex_concussion_audio.md)
* Added spatial impacts, distinct firing fallbacks and preloading.
* Headless rifle, game audio and ENet tests passed.

### 2026-12-22 — Concussion Rifle and lower oasis (Codex)

* [Controls and verification](updates/2026-12-22_codex_concussion.md)
* Added slot 8, shared power cells, two firing modes, pickups, disarm and pack recovery.
* Date palms and Azure Fernblossoms grow along the lower pool. Check the full local map for sightlines.

### 2026-12-19 — Canyon weathering and skyline (Codex)

* [Comparison and test notes](updates/2026-12-19_codex_weathering.md)
* Added mineral veins and runoff, industrial panel wear and two indexed mountain rings outside the playable bounds.
* Check performance on the full imported level in Phase 3F.

### 2026-12-19 — Canyon contact detail (Codex)

* [Comparison and checks](updates/2026-12-19_codex_contact_detail.md)
* Dry seams shade both surfaces. Batches of small rocks hug the wall without adding physics bodies.
* Two split-ramp placement assertions also fail with the Phase 2 loader. Pickup code is unchanged.

### 2026-12-19 — Stone variation (Codex)

* [Material changes and checks](updates/2026-12-19_codex_variation.md)
* The shader varies stone and grit using existing images. Optional images go in `assets/materials/oasis/variants/`.
* This branch includes the clarity pass and preserves its settings.

### 2026-12-19 — Canyon clarity (Codex)

* [Rendering settings and test notes](updates/2026-12-19_codex_clarity.md)
* Lowered outdoor and sheltered fog, bloom and sun halos. Enabled native 3D scale and 8× anisotropic filtering.
* Check performance on integrated graphics with the full imported map.

### 2026-12-19 — Stone material blending (Codex)

* [Before and after, backup and playtest](updates/2026-12-19_codex_stone_blend.md)
* The OBJ loader records seam distances and the canyon shader softens dry inside corners. No level conversion is required.
* Verified a test corner. Check the imported Canyon Oasis ramp and performance on the laptop.

### 2026-12-18 — GLB loot backpacks (Codex)

* [Model mapping and playtest](updates/2026-12-18_codex_pack_glbs.md)
* Outlander and Orbit now use the supplied models. All six packs share a centered 55 cm preview and drop.
* Allow a full Godot import after pulling the new asset paths. Profile IDs are unchanged.

### 2026-12-18 — Dark visuals (Codex)

* [Phase 11 changes and playtest steps](updates/2026-12-18_codex_dark_fx.md)
* Added visual feedback for all five Dark powers. The host still resolves targets, impacts and damage.
* Update both peers for debris motion and impact events. Phase 12 covers third-person animation.

### 2026-12-18 — Light visuals (Codex)

* [Phase 10 changes and playtest steps](updates/2026-12-18_codex_light_fx.md)
* All five Light effects use existing gameplay timers and damage results. Settings includes Reduced Flashes.
* Update both peers for the Absorb visual event. Phase 11 covers Dark visuals.

### 2026-12-18 — Clan startup cards (Codex)

* [x] Show UMD and Xycore before fading into the menu.
* Kept the single-input skip and existing match loading screens.
* [Intro details and verification](updates/2026-12-18_codex_clan_intro.md)

### 2026-12-18 — Neutral visuals (Codex)

* [Phase 9 changes and playtest steps](updates/2026-12-18_codex_neutral_fx.md)
* Update both peers for the new launch and Pull visuals. Existing local map and audio imports work.
* Next up is Phase 10, Light visuals.

### 2026-12-18 — Force action bars (Codex)

* Added keyboard-only gear and Force rows with Alt shortcuts and live countdowns.
* [Phase 8 controls, migration and tests](updates/2026-12-18_codex_force_bars.md)
* Both peers should pull before testing the new timer fields. Next up is Phase 9, Neutral visuals.

### 2026-12-18 — Industrial and Oasis terrain (Codex)

* [x] Switch to the Industrial PNG with a skippable fade.
* [x] Measure across ramp faces and wrap blast marks around corners.
* [x] Warm up blast effects and audio during loading. Check laptop timing and the imported bend in [the handoff](updates/2026-12-18_codex_oasis_fx.md).

### 2026-12-18 — UMD Creations and Oasis follow-up (Codex)
* [Menu controls, credits and playtest](updates/2026-12-18_codex_umd.md)
* Skip the studio mark with a key or click. Menu hover and press sounds follow SFX volume.
* Restart the match for updated ramp centering and surface-following blast marks.

### 2026-12-18 — Oasis pickup placement (Codex)
* [Refresh and ramp playtest](updates/2026-12-18_codex_placement.md)
* Run `python tools/oasis_stations.py` once on each host to recover both shield types from the default Steam archive.
* The host centers wall-side supplies over narrow ledges and leaves rack positions alone.

### 2026-12-17 — Rail charge flight (Codex)
* [Flight tuning and playtest](updates/2026-12-17_codex_rail_flight.md)
* Both modes use a larger projectile and a fading smoke trail.
* Update both peers for the new 24 m/s speed.

### 2026-12-17 — Rail Detonator (Codex)
* [Controls, tuning and network limits](updates/2026-12-17_codex_rail.md)
* Update both peers. Use 5, left click for impact and middle mouse for sticky fire.
* Existing Oasis racks now support launchers. Thermal belts refill G.

### 2026-12-17 — 3D loot and medical pickups (Codex)
* [Model mapping, Bacta controls and playtest](updates/2026-12-17_codex_medical_packs.md)
* Pull on both computers and let the six GLBs import. Existing Oasis layouts get generated medical placements.
* Outlander and Orbit still use PNGs. Press B to use a stored tank.
### 2026-12-17 — Crossbow hold and ricochet (Codex)
* [Charge and bounce test](updates/2026-12-17_codex_crossbow_hold.md)
* Primary audio loops through full charge until fired or canceled.
* Secondary bolts now bounce on built-in CSG walls. Update both peers.

### 2026-12-17 — Crossbow and secondary fire (Codex)
* [Controls and test notes](updates/2026-12-17_codex_crossbow.md)
* Update both peers. Slot 4 spends power cells and supports Force Pull, pickups and death packs.
* Check sights and swing timing in game. The OBJ uses a procedural material.

### 2026-12-17 — Loot backpacks (Codex)
* [Setup and playtest](updates/2026-12-17_codex_backpacks.md)
* Update both clients. Character selection and pickup replication now carry pack data.
* Packs use camera-facing PNGs pending 3D models. Older profiles default to Outlander.

### 2026-12-17 — Arena audio (Codex)
* [Audio setup and playtest](updates/2026-12-17_codex_arena_audio.md)
* Pull on both peers for Force and damage RPC changes. Existing catalogs work.
* Check pickup and respawn sample choices and the underwater mix in game.

### 2026-12-17 — Combat and movement audio (Codex)
* [8C.1 and 8C.3 playtest](updates/2026-12-17_codex_combat_audio.md)
* Existing local catalogs work without extraction. Pull on both clients for the updated hit marker RPC.
* Check the balance in game. Force and pickup audio passes remain.

### 2026-12-17 — Original supply racks and audio library (Codex)
* [Phase 8A/B setup and testing](updates/2026-12-17_codex_stations.md)
* Run the local sound extractor with --oasis to refresh default-scale stations and audio together.
* Verify retail rack counts and review sound aliases before 8C.

### 2026-12-17 — Ammo and sound (Codex)
* [Model mapping and sound settings](updates/2026-12-17_codex_ammo_music.md)
* Three imported pickups use procedural finishes. Supply amounts are unchanged.
* Music defaults to 35%. Set the mix in Settings from the lobby or pause menu.

### 2026-12-17 — Environmental physics (Codex)
* [Phase 7 controls, placement and pickup settings](updates/2026-12-17_codex_environmental_physics.md)
* The host selects floor positions and resolves Throw, Pull, supplies, drops and water impacts.
* Verify placements on the locally converted map. Ammo models are temporary and energy boxes default to 20.

### 2026-12-17 — Player formatting (Codex)
* [Pull conflict diagnosis](updates/2026-12-17_codex_player_eof.md)
* Removed one trailing blank line from jk_player.gd.
* Godot parser and whitespace-only diff checks passed.

### 2026-12-17 — Dark powers (Codex)
* [Phase 6 controls, tests and timing assumptions](updates/2026-12-17_codex_dark.md)
* Grip interrupts and exact pulse totals, single-target Lightning and collision-based Destruction.
* Throw requires authored debris. Phase 7 adds map placements and respawns.

### 2026-12-17 — Light powers (Codex)
* [Phase 5 interactions, tests and limits](updates/2026-12-17_codex_light.md)
* Blinding releases outgoing Grip. Seeing reveals concealed weapons.
* Absorb processes Force damage before Protection. Bolts ricochet even after the bonus is depleted.

### 2026-12-17 — Movement controls (Codex)
* [Run and jump controls and tests](updates/2026-12-17_codex_run_jump.md)
* Hold Shift to run. Space jumps or swims up even during Speed.
* F5 and F6 still cast Jump and Speed.

### 2026-12-17 — Neutral powers (Codex)
* [Phase 4 controls, tests and map contracts](updates/2026-12-17_codex_force_neutral.md)
* Jump supports tap and hold. High-speed collisions can damage the player.
* Pull disarms blasters. Seeing exposes hidden targets. Use matching builds on both PCs.

### 2026-12-17 — Force targeting (Codex)
* [Controls and tests](updates/2026-12-17_codex_force_targeting.md)
* Hold F or direct Pull and release on a valid lock. Hosts validate the specific target before spending energy.
* Update both peers. Next up is Neutral mechanics.

### 2026-12-17 — Force stars and alignment (Codex)
* [Phase 2 preview and tests](updates/2026-12-17_codex_force_stars.md)
* Light and Dark lock each other at all ranks. Full rank 8 sides grant a free four-star bonus.
* Older mixed builds split into two profiles. Update host and clients together.

### 2026-12-17 — Force multiplayer foundation (Codex)
* [Phase 1 tests and limitations](updates/2026-12-17_codex_force.md)
* Host resolves casts and syncs the Force meter, active effects and movement impulses.
* Both peers need this revision. Phase 2 covers alignment and stars.

### 2026-12-17 — Force roadmap (Codex)
* [Plan and handoff](updates/2026-12-17_codex_force.md)
* Documented all 15 phases and original values.
* Ultimate unlocks remain an open decision.

### 2026-12-17 — Force power icons (Codex)
* [Artwork and testing](updates/2026-12-17_codex_power_icons.md)
* Added twelve icons from a single sheet to the Force Powers preview.
* Character tests check that all twelve textures load.

### 2026-12-17 — Character editor (Codex)
* [Character profiles and testing](updates/2026-12-17_codex_character_editor.md)
* Choose Character manages local presets. Multiplayer now uses each player's public selections.
* Rank changes Force capacity and regeneration. Star allocation is deferred.

### 2026-12-17 — Portrait revision (Codex)
* [Loading artwork and review steps](updates/2026-12-17_codex_statue_portraits.md)
* Updated the Carlson and Bear likenesses and kept Bear’s aviators.
* Only the background image changed in game.

### 2026-12-17 — Statue loading screen (Codex)
* [Phase 8B artwork, timings and test steps](updates/2026-12-17_codex_statue_loading.md)
* Solo, host and join now show map progress and objectives behind a fade into play.
* Shared splash meshes and an isolated warmup viewport reduce first-use compilation stalls.

### 2026-12-16 — Oasis optimization (Codex)
* [Phase 8 benchmark and test steps](updates/2026-12-16_codex_oasis_performance.md)
* Combined rigid meshes and split shoreline batches into local groups for camera culling.
* Spatially indexed pool footprints. Test the deep end and check frame times on the local conversion.

### 2026-12-16 — Pool depth and wakes (Codex)
* [Phase 7 changes and test steps](updates/2026-12-16_codex_pool_wakes.md)
* Extended pools below the lowest geometry while retaining shoreline and tunnel checks.
* Added fading splash rings and directional wakes. Verify the deep pool on the local conversion.

### 2026-12-16 — Oasis vegetation and swimming (Codex)
* [Phase 6 changes and test steps](updates/2026-12-16_codex_oasis_wind.md)
* Clustered shoreline foliage, leafy vines and palm crowns move in the same breeze.
* Swimming checks surface triangles and depth. Verify the lower bank and submerged tunnels on the local conversion.

### 2026-12-16 — Cliff erosion (Codex)
* [Phase 5 changes and test steps](updates/2026-12-16_codex_cliffs.md)
* Layered sandstone shelves and fractured rock shading replace repeated rounded outcrops.
* Inspect high shelves and sconce placement on the local Oasis conversion.

### 2026-12-16 — Golden-hour lighting (Codex)
* [Phase 4 changes and test steps](updates/2026-12-16_codex_golden_hour.md)
* Warm sun, cool fill and distance haze separate ledges from the canyon walls. Dust and mist respond to light.
* Check the exposure transition under low roofs on the local Oasis conversion.

### 2026-12-16 — Water meets stone (Codex)
* [Phase 3 changes and test steps](updates/2026-12-16_codex_wet_shore.md)
* Wet sand follows the curved bank and river stones catch moving pool light.
* Check the lower pool at walking height on the local Canyon Oasis conversion.

### 2026-12-16 — Sandstone walkways (Codex)
* [Phase 2 changes and test steps](updates/2026-12-16_codex_sandstone.md)
* Imported rock ledges have weathered slab faces, rounded bevels and recessed joints.
* Check the upper walkway in the local Canyon Oasis conversion. Collision and water are unchanged.

### 2026-12-16 — Cinematic water (Codex)
* [Phase 1 changes and test steps](updates/2026-12-16_codex_cinematic_water.md)
* Shared pool water now softens distant ripples and reflects a simulated canyon skyline.
* Check the high ledge and swim view on the local Canyon Oasis conversion before starting sandstone work.

### 2026-12-15 — ShootyQ: Carlson 3D Character Model + 1st/3rd Person Camera & Saber Swings
- Moved `carlson_model.glb` into `assets/models/characters/carlson_model.glb` and wired it directly into `scripts/player/jk_player.gd` (replacing the placeholder capsule automatically).
- Hooked up Carlson's built-in Mixamo animations (`Idle_6`, `Alert`, `Walking`, `Running`, `Jump_Run`, `Swim_Forward`, `Swim_Idle`, `Right_Hand_Sword_Slash`, `Thrust_Slash`) with automatic loop setup, horizontal root-motion pinning (so swimming/slashes stay inside the collision capsule), and multiplayer RPC animation sync.
- Added over-the-shoulder **3rd-person camera** toggle on **`F1` or `V`**, with a 3rd-person lightsaber attached to Carlson's `mixamorig:RightHand` bone (`BoneAttachment3D`). In 1st person, Carlson switches to shadows-only so your camera never clips inside the model while still casting a full body shadow.
- Upgraded combat controls: **LMB** slashes the saber (2-hit combo in both 1st & 3rd person), **RMB / Q** ignites/retracts the blade. See `updates/2026-12-15_shootyq_carlson_character_and_camera.md`.
- Wired custom Meshy lightsaber hilt (`assets/models/weapons/shootyq_saber.glb`) via reusable `scripts/weapons/lightsaber_visual.gd` into both 1st-person and 3rd-person with a 3-layer movie-style plasma blade (hot white core + inner/outer additive glow + emitter flare), smooth ignition/retraction, live hum flicker, mouse-look sway, walk/run bob, strafe tilt, and 2-hit diagonal slash arcs.
- Added Bear (`assets/models/characters/bearm000.glb`) as the default starter character with Lobby Character selector (`Bear (bearm000)` / `Carlson`), automatic Mixamo animation sharing from `carlson_model.glb`, real sliced 1st-person arms (`bearm000_fp_arms.glb` & `carlson_fp_arms.glb`), and signature custom sabers: **Bear** wields `bearm000_saber.glb` with an **Amethyst Purple** plasma blade, and **Carlson** wields `shootyq_saber.glb` with an **Emerald Green** plasma blade!
- Remade the 16:9 classic JK Home Screen (`assets/ui/jk_menu_bg.jpg`, `scripts/main.gd`) with hover-lit golden text & collapsible Multiplayer drawer.
- Wired **Bryar Pistol** (`assets/models/weapons/bryar.glb`) and **Stormtrooper E-11 Rifle** (`assets/models/weapons/stormtrooper.glb`) with **`1` Saber (3rd-person) / `2` Bryar (1st-person) / `3` E-11 Rifle (1st-person)** switching, glowing red plasma bolts (`scripts/weapons/blaster_bolt.gd`), muzzle flash, recoil kickback, spark impacts, live ammo counter, and multiplayer sync!
- Added Bear's modern shooter upgrades: **Hip-fire vs. Aim Down Sights (`RMB`)** with sight centering, FOV zoom, tighter spread & precision red-dot reticle; **weapon weight movement speed** (Saber 100%, Bryar 94%, E-11 85%, ADS 65%); **quick-throw Thermal Detonator hotkey (`G`)** (`scripts/weapons/thermal_detonator.gd`) with bouncing physics, blinking LED & shockwave explosion; and guaranteed **lightsaber & explosion audio** (OG `.wav` extractor + built-in Star Wars synth fallback in `scripts/audio/jk_audio.gd`)!

### 2026-12-15 — Pool and stream shorelines (Codex)
* [Update and test steps](updates/2026-12-15_codex_shorelines.md)
* Pools and streams use the same moving ripples as the waterfall outflow.
* Check the reed line and channel mouth on the locally converted Canyon Oasis map.

### 2026-12-15 — Waterfall and outflow (Codex)
* [Update and test steps](updates/2026-12-15_codex_waterfall.md)
* The waterfall now splits into five jets with animated foam and a ground-following channel.
* Check the shoreline connection in the locally converted Canyon Oasis scene.

### 2026-12-15 — Classic Desert Oasis Overhaul: Refractive Water, Swimming, Organic Rock, Star Wars Sconces & Natural Shoreline (Antigravity / ShootyQ)
* **Update note:** [`updates/2026-12-15_shootyq_oasis_lighting_and_shoreline.md`](updates/2026-12-15_shootyq_oasis_lighting_and_shoreline.md)
* **Backup snapshot:** Branch `backup/pre-organic-rock` & tag `v0.2-pre-organic-backup`.
* **Done:**
  * Converted 1:1 **Canyon Oasis (`m10.jkl`)** from `JK1MP.GOB` (run `python tools\jkl_to_godot.py "...\JK1MP.GOB" --map m10.jkl --name canyon_oasis` locally).
  * Upgraded `shaders/flowing_water.gdshader` to real screen-space optical refraction, depth-based Beer-Lambert clarity, sunlit underwater caustics, and soft animated lapping shoreline foam (Compatibility + Forward+ safe).
  * Added full 3D swimming + surface breach/Force-Jump + splash particles (`scripts/player/jk_player.gd`) + underwater tint (`scripts/ui/jk_hud.gd`) + per-pool `Area3D` water volumes.
  * Added 5 distinct seamless Oasis PBR texture sets (`assets/materials/oasis/`), multi-texture stratified `shaders/canyon_rock.gdshader`, automatic organic rock subdivision/corner-rounding/displacement (`scripts/maps/auto_collision_map.gd`), 360° mountain vista + palms (`scripts/maps/oasis_environment.gd`), iconic **Star Wars louvered wall sconces** (`scripts/maps/star_wars_lights.gd`), and natural river boulders, oasis reeds & textured wet-sand shoreline around the pool base!
* **Next up for Bear / ShootyQ:**
  * Run `git pull`, convert `m10.jkl` locally, and test Host/Join multiplayer on Canyon Oasis together!
  * Start Phase 2/3: Lightsaber directional swings + Force Push + Bryar/E-11 Blaster.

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
