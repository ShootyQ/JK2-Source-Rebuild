# Phase 9 — Neutral Force visuals

* Date 2026-12-18
* Dev Codex
* Branch `feat/neutral-fx`

## Changes

* An approved Force Jump kicks up dust on dry ground or throws spray, mist, droplets and expanding rings from the water surface. A brief distortion appears only for the caster.
* Speed eases the field of view up by at most six degrees while moving and draws faint streaks near the screen edges. Aiming keeps the weapon zoom. Shallow wakes use the existing water wave budget.
* Pull sends a spinning visual copy along an arc toward the caster. Switches stay in place and show the incoming light trails. The host still resolves inventory immediately.
* Seeing lifts shadows, keeps the HUD clear and marks visible players in cyan and visible switches or tagged secrets in gold. Existing blindness suppresses markers. The scan checks cover ten times per second.

## How to try it

1. Update both peers. Use a character with stars in all four Neutral powers.
2. Compare Space with Alt+1 on the ground, then use Alt+1 near the pool surface. Check the launch from another player's view.
3. Press Alt+2 and sprint, stop, aim and run through shallow water. Check that the wake settles.
4. Press Alt+3 and look at a switch and an opponent using Persuasion. Move behind solid cover.
5. Hold Alt+4 on an eligible weapon, supply or switch and release. Check both cameras and compare with releasing after breaking the lock.

## Handoff

Run test_force_targeting with a display for both camera modes. The ENet test covers replicated disarms and breaches. The swimming and running tests check wake strength, idle FOV and normal jumps. The visual fixture uses software OpenGL. Test integrated-GPU timing in an imported Canyon Oasis match. Phase 10 covers Light visuals.

Two split-ramp assertions in test_oasis_interactions fail identically on the Phase 8 baseline (1c5d452). This change leaves the existing placement algorithm intact.
