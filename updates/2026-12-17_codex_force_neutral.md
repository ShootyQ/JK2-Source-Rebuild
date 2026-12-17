# Neutral powers

2026-12-17 · Codex · `feat/neutral`

## Try it

Pull the same build on both PCs and launch with F5 in Godot. Assign stars in all four Neutral powers. Z/X and F still work alongside the direct keys.

* **F5 Jump** costs 20. Tap for maximum lift. Hold past 180 ms to start low and build up to an automatic launch at two seconds. Try it running, near the water surface and during Grip. Grip only allows vertical lift. Space also charges with Shift or Speed.
* **F6 Speed** costs 20. Test running, swimming and changing direction in the air. Recasting cannot extend the timer.
* **F7 Seeing** costs 30. Try it before and after Blind. Existing blindness remains. Look for the concealed opponent and check visibility in dark corners.
* **F8 Pull** costs 20 on success. Hold over a player wielding a Bryar or E-11 and release. The victim switches to saber and loses that slot until respawn or pulling the same slot back. Duplicate weapons grant no extra ammo. Sabers and active Absorb on either player prevent disarm.

## Implementation notes

The tap window and impact formula are provisional. Damage starts above 22 m/s on landings, 15 on ceilings and 17 on walls with three or more Speed stars. Each excess m/s deals three damage, capped at 100 per impact with a 0.3 second cooldown. Water is exempt. Movement owners report their own collisions. The host checks sender and life and applies damage but cannot independently reconstruct missed reports.

Phase 7 needs map content. Use stable Node3D paths in group `force_pullable`, a read-only `can_force_pull(caster)` and host callback `force_pull(caster)` to collect or activate and replicate the result. Increment metadata `pull_version` on reuse. Tag breakable wall centers with `force_destructible` for gold Seeing markers. The future automap can query `seeing_contacts()` for players, pullables, `force_object` and `force_projectile` nodes. No automap UI yet.

## Verification

Godot 4.7.2 headless scripts in tools cover Neutral timers, impacts, a mock pickup, ENet disarm and breach, star builds and Oasis swimming. Run test_force_targeting.gd with a display for camera locks, tap, hold and Grip. Some tests report ObjectDB leaks on shutdown. Two physical Windows PCs and collision feel still need playtesting. Phase 5 covers Light powers.
