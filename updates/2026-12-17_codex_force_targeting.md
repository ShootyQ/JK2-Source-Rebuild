# Force targeting

2026-12-17 · Codex · `feat/force-targeting`

## Controls

Pull the same commit on both PCs. Equip Pull, Blinding, Throw or Grip with Z/X, hold F and release when the rings settle on an opponent. F8 targets Pull directly. Rebound actions work too. Cycling or opening the pause menu cancels. The reticle indicates range, low energy and recovery. Cyan, green and red identify Neutral, Light and Dark.

## Authority and coverage

The local camera ranks visible opponents with a small preference for the current lock. The head also needs a clear view in both camera modes. On release, the client identifies the displayed player and their current life. The host checks identity, life, sight, aim, range, concealment and normal cast requirements before charging Force. Persuasion hides a target unless the caster has Seeing. Range uses player positions so changing camera or landing animation cannot change the reach.

- Run `godot --script tools/test_force_targeting.gd` with a display for captured input, both cameras, cover during acquisition and release, range loss, cancellation, Seeing and respawn.
- Run `godot --headless --script tools/test_force_network.gd` for two loopback peers, including client and host cover rejection.
- In a match, try moving behind a pillar while targeted. Release should cost nothing if the lock is invalid. Verify an enemy walking across the reticle after release cannot take the intended target's place.

Phase 3 targets players. Pull still moves players and Throw still uses temporary rock effects. Disarming, pickups and debris are scheduled for phases 4, 6 and 7. Server checks use the latest replicated pose. Test real-world latency separately.
