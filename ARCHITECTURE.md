# ARCHITECTURE.md — Godot 4 Technical Map

## 1. High-Level Directory Layout

```text
project.godot               # Godot 4.3+ config, input map, Compatibility renderer
scenes/
  main.tscn                 # Entry scene: Host / Join / Solo Test lobby + MultiplayerSpawner
  player/
    jk_player.tscn          # CharacterBody3D + 1st/3rd-person camera + saber + MultiplayerSynchronizer
  maps/
    test_cavern.tscn        # Starter cavern with curved CSG arches, flowing water, dynamic lighting
  props/                    # Modular interactive props (blast doors, buttons, pickups)
  weapons/                  # Individual weapon scenes
  ui/                       # HUD scenes (dual-dial health/shields/ammo/mana, scoreboard)
scripts/
  main.gd                   # ENetPeer Host/Join/Solo manager + player spawning
  player/
    jk_player.gd            # JK movement, Force Jump, Force Speed, 1st/3rd camera, saber toggle
  weapons/                  # WeaponBase, saber combat, projectile bolts
  force/                    # ForcePower base resource + ForceManager
shaders/
  flowing_water.gdshader    # Dual-scrolling normal-map flowing water with Fresnel & foam
assets/
  models/                   # Meshy / Blender .GLB models
  materials/                # Custom PBR textures & .tres materials
  audio/                    # Saber hum/clash, blasters, Force SFX, ambient water
tools/
  README.md                 # Python helper scripts (e.g., .JKL -> Godot importer)
```

---

## 2. Multiplayer Model (ENet)

* **Lobby (`scripts/main.gd`):**
  * **Loading:** `scripts/ui/loading_screen.gd` covers connection, threaded scene loading, main-thread terrain assembly and player spawning. `scripts/water_fx.gd` warms shared meshes in a private viewport before the overlay fades. Headless runs skip the render waits.
  * **Solo Test:** Starts a local host (peer ID `1`) with no external network traffic—instant 1-click testing.
  * **Host Game:** Creates an `ENetMultiplayerPeer` server on port `7777` (configurable), spawns host player, and listens for joining peers.
  * **Join Game:** Connects to `<IP>:7777` and lets `MultiplayerSpawner` replicate all players automatically.
* **Character selection:** `scripts/ui/character_editor.gd` manages the local roster through `scripts/player/character_profiles.gd`. The model and saber catalogs are independent. The display name, model ID, saber ID, rank and sanitized star allocations are shared. The host validates the request and calls `MultiplayerSpawner.spawn`. Its custom callback sets those fields before player initialization on every peer.
* **Authority (`scripts/player/jk_player.gd`):**
  * Each spawned `JKPlayer` has its node name set to its `peer_id` and `set_multiplayer_authority(peer_id)` called in `_enter_tree()`.
  * Only the owning client processes local input and activates its `Camera3D`.
  * `MultiplayerSynchronizer` replicates body position, rotation and head rotation across peers.
  * The server owns the ForceSystem child on every replica. Owners request powers by ID, sequence and life. Targeted requests also identify the locked peer and target life. The server revalidates sight and range before spending Force. The host checks the build and resolves effects using the replicated head pose. Reliable snapshots reconcile energy and timers. The movement owner applies server impulses. See [Force phase 1](updates/2026-12-17_codex_force.md).

---

## 3. Planned Modularity (to prevent merge conflicts)

* **Weapons** — The player owns slot selection, visuals and inventory. The server-owned Crossbow child in scripts/weapons/crossbow.gd checks the requesting owner, charge time, cooldown and available power cells. It broadcasts one confirmed volley. The host and shooter each apply its cost once. Wall bounces use blaster_bolt.gd and are separate from Force deflection.
* **Force Powers:** Each power is a `Resource` (`ForcePower`) with `activate(player)` so adding a new Force power never requires editing another power's code.
* **Maps:** Every map is a self-contained `.tscn` in `scenes/maps/` with a `SpawnPoints` node containing `Marker3D` children. `main.gd` automatically spawns players at those markers.

## Canyon Oasis interactions

Converted Oasis and m10 maps create an OasisInteractions node in auto_collision_map.gd. The host runs scripts/maps/oasis_layout.gd after collision and waterfall placement. It sends the resulting ordered layout to subscribers. Stable negative pickup IDs and per-item versions let ForceSystem reject stale pulls. The host resolves proximity collection, switch state and respawns. Health and weapons use the existing player RPCs. Supply deltas go to the owner and the server mirrors energy consumption.
Once collision is ready, scripts/maps/ramp_sites.gd uses the original OBJ vertices and finished terrain to locate the upper wall switch and three pairs of recessed openings. The ramp_grid layout entry carries a panel transform, three endpoint pairs and optional deck-relative points shared by rendering and damage. RampGrid validates switch range and line of sight, resolves damage on the server and sends reliable pulse events to subscribed peers. Late joiners receive the current power state and live time. RampArcs draws a single additive mesh with the Compatibility renderer.


The host reuses six versioned pack slots for death drops, replacing the oldest when full. Each active slot carries the validated profile skin and an inventory snapshot through both live updates and late join. A successful touch or Pull consumes the whole pack. The host mirrors remote grenade and cell costs and sends loot gains to the owner. scripts/maps/pickup_models.gd scales the centered GLBs for both gear previews and drops. The player retains a reference to the selected resource to avoid loading it on death. All six skins use GLBs from `assets/models/backpacks/` keyed by profile ID. The loader centers the mesh on the rotation axis and sets its height to 0.55 m.

The medic case restores health immediately. Bacta uses the same pickup and Force Pull checks but stores a charge on the server and owner. The host validates use against the current life, available tanks and missing health before publishing vitals and the remaining count.

scripts/player/force_debris.gd simulates managed bodies on the host. scripts/maps/oasis_interactions.gd batches changed poses at 15 Hz and sends reliable resting poses, pickup transitions and water events. Clients interpolate frozen bodies. Each body tracks its last sequence to reject stale packets across delivery modes. scripts/maps/oasis_props.gd owns visual construction, including the three imported ammo meshes with normalized finishes from shaders/ammo.gdshader.

## Audio mix

default_bus_layout.tres routes Music and SFX through Master. scripts/main.gd fades a single local music player between lobby and arena. Route new gameplay and ambience players to SFX before playback. JKUserSettings saves linear gains locally in settings.json and mutes each bus at zero.

## Original supply stations and audio inventory

tools/oasis_stations.py reads m10 THINGS and sector vertices into a local, ignored assets/models/maps/m10_pickups.json. The m10 converter, the sound extractor with --oasis and the standalone oasis_stations.py command generate this file. The host measures connected walkable spans across the grade using scripts/maps/oasis_faces.gd, a spatial index of the final solid mesh. It checks midpoint support and clearance before publishing non-rack positions. Level landings use the wall direction and unindexed maps retain the raycast fallback. The host replaces generated placements per recognized supply type. Rack entries share the layout RPC but never consume pickup IDs. Rotation and reappearance affect visual children only.

tools/extract_jk_sounds.py keeps runtime aliases under assets/audio/jk and stores archive variants and a JSON catalog in its library subdirectory. Godot skips importing the library. Both directories are local to the player.

JKAudioLoader indexes the local 8B catalog once, tries exact samples before flat aliases and synthesized fallbacks, and caches by sound name and loop mode. scripts/audio/movement_audio.gd maps ground ray face indices to converted mesh material names. Jolt face indices are enabled for that lookup. Saber contacts reuse server hit confirmation and do not affect damage.

scripts/audio/arena_audio.gd runs under each player. Confirmed casts and vitals drive feedback. Local channels play in 2D, while remote channels follow the pawn in 3D and respect Persuasion. Remote steps use replicated motion. The local listener controls SFX bus slots 0 (reverb from map cover) and 1 (underwater low-pass), resetting both on exit. Music stays on its own bus.

### Concussion Rifle and basin plants

The Concussion child validates each shot on the host against ownership, equip state, life, power cells and cooldown. Both modes raycast from the muzzle toward the camera target. The primary impact checks line of sight for splash damage. The focused shot only hits the first target. Peers receive the resolved endpoints, primary surface normal and remaining power cells. ConcussionFX animates the cosmetic pulse or pressure rings locally. A zero normal suppresses the explosion and impact audio for safety fire and misses.

OasisInteractions builds cosmetic plants after receiving the supply layout. OasisPlants samples the low PoolArea footprints, checks dry bank elevation and clearance, and offsets each GLB by its root position. Plants have no physics bodies or replicated state.

### Rail Detonator

Each pawn owns a server-authoritative RailLauncher child. The owner submits aim, muzzle, mode and life ID. The host validates the request, spends one charge, and broadcasts launch, attachment and removal by shot ID. RailCharge sweeps each physics step on the host. Clients animate flight and follow the attachment in target-local space. Only the host applies damage and routes knockback through the existing Force impulse RPC. The thermal blast renderer is shared independently of thermal damage.

Oasis uses `detonator` for the launcher, `rail` for three charges and `thermal` for the three-grenade belt. The single projectile GLB is separate from the triple ammo pack.

### Startup and menu feedback

Main adds StudioIntro once at startup. Its reveal_menu signal shows LobbyUI behind the fading curtain after UMD and Xycore, or immediately on skip. MenuAudio owns the two SFX voices shared by the lobby, pause, settings and character editor. JKAudio resolves the local samples or synthesizes short replacements. The Volkhov license is bundled in assets/ui/fonts.

### Blast marks

BlastMark.terrain clips indexed triangles around the impact. The scorch shader fades by 3D distance across floors, bevels and walls. BlastMark.project samples collision on unindexed surfaces. During loading, scripts/weapons/blast_warmup.gd caches sounds and renders the effects in a separate offscreen world. Thermal and rail detonations share this visual effect. Damage resolution runs separately.

### Force and equipment bars

`scripts/ui/action_bars.gd` draws a read-only HUD using the existing power icons and the seven silhouettes in `assets/ui/inventory.svg`. The local player supplies inventory counts and ownership alongside the Force summary. The host includes remaining shared cooldown, outgoing Grip and Deadly Sight in Force snapshots. Their display copies tick down separately from cast validation.

`user_settings.gd` stores Alt shortcuts in the existing key code field using KEY_MASK_ALT. Light and Dark shortcuts can overlap because characters cannot learn both. The player routes Force input before weapon selection. Direct powers and F share activation, and held powers recognize the base key release even if Alt was released first.

### Dark Force visuals

`dark_fx.gd` attaches to each player. The host resolves visible targets and damage before sending strike endpoints. Each peer builds one ribbon mesh per strike and derives the starting position from the local camera mode and skeleton. Grip affects the character rig only. Debris snapshots include an in-flight flag that drives a separate mesh pivot. Cosmetic launch and impact events use the existing map subscription list.

A shared four-light ceiling bounds Dark spell lighting. Each map reflects its latest strike using the water shader's perturbed view ray. Destruction tests actual pool footprints before emitting spray and adding a wave. The loading viewport exercises the energy materials.

### Light Force visuals

Each player owns a `light_fx.gd` node. Particle batches share geometry while uniforms, cloak materials and shield hit history stay local to each player. Force timers drive visibility. Persuasion restores original materials and shadow settings on exit. The host sends an unreliable direction for absorbed damage and each peer uses its local bolt collision for shield ripples. The loading viewport exercises all three shaders. Reduced Flashes affects only local rendering.

### Neutral Force visuals

The host sends launch positions and Pull source paths from the accepted cast in `force_system.gd`. `neutral_fx.gd` creates temporary world-space children of the caster, copies mesh geometry without scripts or colliders, and follows the caster during Pull. The existing offscreen loading viewport warms these effects. The HUD draws markers and speed streaks above a local screen shader that is hidden outside Jump and Seeing. Visible nodes tagged `force_secret` or `force_destructible` participate in Seeing's line-of-sight scan.

### Stone floor and wall contacts

During OBJ loading, `auto_collision_map.gd` matches welded stone edges on walkable faces to walls rising from those planes. It follows the corresponding subdivision points after displacement and stores up to two distances in UV2, offset by one metre so zero means no data. `canyon_rock.gdshader` takes the minimum after interpolation and reuses the sand texture to blend color, polish and normal detail. The runtime mesh keeps its original positions and triangle order.
