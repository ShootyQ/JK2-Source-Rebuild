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
* **Character selection:** `scripts/ui/character_editor.gd` manages the local roster through `scripts/player/character_profiles.gd`. The model and saber catalogs are independent. Only the display name, model ID, saber ID and rank are shared. The host validates the request and calls `MultiplayerSpawner.spawn`. Its custom callback sets those fields before player initialization on every peer.
* **Authority (`scripts/player/jk_player.gd`):**
  * Each spawned `JKPlayer` has its node name set to its `peer_id` and `set_multiplayer_authority(peer_id)` called in `_enter_tree()`.
  * Only the owning client processes local input and activates its `Camera3D`.
  * `MultiplayerSynchronizer` replicates `position`, `rotation`, `saber_active`, and `camera_pitch` across peers.
  * Combat damage, Force pushes, and pickups will be validated via `@rpc("any_peer", "call_local")` on the server (peer `1`).

---

## 3. Planned Modularity (to prevent merge conflicts)

* **Weapons:** Each weapon inherits from `WeaponBase` (`scripts/weapons/weapon_base.gd`) and lives in its own `.tscn` + `.gd`.
* **Force Powers:** Each power is a `Resource` (`ForcePower`) with `activate(player)` so adding a new Force power never requires editing another power's code.
* **Maps:** Every map is a self-contained `.tscn` in `scenes/maps/` with a `SpawnPoints` node containing `Marker3D` children. `main.gd` automatically spawns players at those markers.
