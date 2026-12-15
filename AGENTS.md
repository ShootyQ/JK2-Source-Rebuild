# AGENTS.md — Instructions for AI Coding Assistants

Welcome! This project is a **two-person + AI-assisted** rebuild of **Star Wars Jedi Knight: Dark Forces II (Multiplayer)** in **Godot 4.3+ (GDScript)**.

Any AI assistant working on this repository **MUST** follow this protocol every session.

---

## Mandatory Session Protocol

### 1. Before Writing Any Code or Editing Any File
1. **Read `PROJECT_STATUS.md` and the latest file(s) in `updates/` first** — especially Section 1 (**Active Work & Conflict Guard**) so you know what the other dev just finished and what they're actively editing.
2. **Check `docs/art_reference/ART_DIRECTION.md`** (and `canyon_oasis_chasm.png`) whenever working on maps, lighting, materials, shaders, weapons, or HUD so everything stays visually cohesive.
3. **Check for conflicts:** If the user asks to work on a file or system listed under **⛔ Do NOT Touch / Wait On** in `PROJECT_STATUS.md`, **stop and warn the user** before making edits, and suggest a non-conflicting task from the checklist instead.
4. **Claim the task:** Add a row to **Active Work** in `PROJECT_STATUS.md` (Dev name, task, branch name, files touched, and what the other dev should avoid while this branch is open).
5. **Always work on a feature branch** (e.g., `feat/dual-dial-hud`, `map/canyon-oasis`, `fix/water-swim`). Never commit unfinished work directly to `main`.

### 2. Before Finishing / Pushing
1. **Write a short update note in `updates/YYYY-MM-DD_<dev>_<topic>.md`** (using `updates/_TEMPLATE.md`) summarizing what got done, how to try it in Godot, and any heads-up for the other dev.
2. **Update `PROJECT_STATUS.md`:**
   * Check off completed items (`[x]`) or mark partial progress (`[/]`).
   * Remove your row from **Active Work** once merged (or leave it with updated notes if still in progress).
   * Add a short dated entry at the top of **Session Handoff Log** linking to your new file in `updates/`.
3. **Update `ARCHITECTURE.md`** if you added a new major subsystem, autoload, or scene folder.

---

## Godot 4 Technical Rules

* **Engine version:** Godot **4.3+** (GDScript 2.0 with static typing wherever practical, e.g., `var speed: float = 8.5`).
* **Renderer:** Default is **Compatibility** (`gl_compatibility`) so integrated laptop GPUs run smoothly. Keep shaders compatible with both Compatibility and Forward+ renderers (avoid Forward+-only compute shaders unless gated).
* **Multiplayer-first:** Every gameplay mechanic (movement, Force powers, saber swings, weapon fire, doors, pickups) must be designed for **ENet Multiplayer** (`@rpc`, `MultiplayerSynchronizer`, `is_multiplayer_authority()`).
* **Plain-text scenes:** Keep `.tscn` and `.tres` files clean and small. Prefer modular child scenes (`scenes/props/`, `scenes/weapons/`, `scenes/ui/`) over giant monolithic scenes so two people rarely edit the same `.tscn`.
* **Assets:** Drop Meshy/Blender exports into `assets/models/` as `.glb` (never commit huge uncompressed `.blend`/`.fbx` raw dumps unless needed). Follow `ASSET_PIPELINE.md`.
* **Never commit `.godot/`** (handled by `.gitignore`).
