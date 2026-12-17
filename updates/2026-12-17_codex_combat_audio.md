# Phase 8C.1 and 8C.3 — Weapons and movement

2026-12-17 · Codex · `feat/combat-footsteps`

## What changed

- Prefer exact WAV names from the local 8B catalog over old aliases. Cache combat and movement clips during player setup. Future extractions also correct thermal, rifle and footstep aliases.
- Both trooper fire samples appear in original fire events. Thermal bounce and detonation follow det.snd and exp_det.snd. The two thermal clicks are provisional. Force Throw has a dedicated slot so changing grenade throws leaves it intact.
- Eight normal blade swings avoid consecutive repeats. A confirmed melee hit against an active saber selects a clash, other hits select body impact. A forward ray checks nearby walls during a slash. These are audio approximations and do not change combat collision or damage.
- Alternate left and right KY movement sounds. Tag metal and earth by converted mesh surface names, default to hard surfaces and prioritize shallow water. Damaging falls retain the heavy landing sound.

## How to try it

Pull the same build on both PCs. Existing 8B libraries work without extraction or map conversion. Check rifle versus pistol, impacts, a bouncing grenade and rapid saber swings. Compare walking, running, jumping and landing on a metal platform and canyon sand. Wade, swim and stop moving. Verify Sound Effects mute leaves music audible.

## Verification and next steps

Run tools/test_game_audio.gd, test_run_jump.gd, test_oasis_swimming.gd and test_force_network.gd headless. The supplied catalog resolved 55 tested keys with fixture audio. Audition actual recordings locally. Separate Force, pickup and spatial audio passes remain.
