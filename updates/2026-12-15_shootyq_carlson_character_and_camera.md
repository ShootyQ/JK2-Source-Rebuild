# Update — Carlson 3D Character Model + 1st/3rd Person Camera

**Date:** 2026-12-15  
**Who:** ShootyQ  

## What Changed
- **Character Model (`assets/models/characters/carlson_model.glb`):**
  - Moved `carlson_model.glb` from repo root into `assets/models/characters/`.
  - Loaded dynamically in `scripts/player/jk_player.gd`, automatically hiding the placeholder capsule.
- **Animations & Root-Motion Pinning:**
  - Wired up Carlson's built-in Mixamo animations: `Idle_6`, `Alert`, `Walking`, `Running`, `Jump_Run`, `Swim_Forward`, `Swim_Idle`, `Right_Hand_Sword_Slash`, and `Thrust_Slash`.
  - Automatically configures looping flags and pins horizontal `mixamorig:Hips` drift on root-motion clips (`Swim_Forward`, `Thrust_Slash`, etc.) so the character never drifts out of its collision capsule.
  - Synced animation states & saber swings over multiplayer RPCs so Bear sees Carlson running, swimming, and slashing!
- **1st / 3rd Person Camera (`F1` or `V`):**
  - **1st Person:** Carlson switches to `SHADOWS_ONLY` (casts a real-time shadow with zero camera clipping) and shows the 1st-person lightsaber viewmodel.
  - **3rd Person:** Over-the-right-shoulder `SpringArm3D` camera (`3.4m` length, player capsule excluded from camera collision), showing Carlson holding a glowing lightsaber attached to `mixamorig:RightHand` via `BoneAttachment3D`.
- **Saber Controls:**
  - **LMB:** Swing saber (2-hit slash combo) — or ignite if retracted.
  - **RMB / Q:** Toggle lightsaber blade ON/OFF.
