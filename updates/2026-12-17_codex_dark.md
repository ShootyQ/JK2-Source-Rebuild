# Dark powers

2026-12-17 · Codex · `feat/dark-powers`

## Try it

Pull the same build on both PCs. Spend all 16 Dark stars at rank 8 to unlock Deadly Sight. Cycle with Z/X and cast with F.

* Hold and release Grip within 10 m. The caster must keep the target in view. Damage to the caster, blindness, cover, death and disconnect release the victim. The victim can turn, attack and use vertical Force Jump. Pulses start at 0.5 s and end half a second before release.
* Hold Lightning on one visible target within 10 m. The host checks the 0.32 s cooldown. A miss spends nothing. Each hit deals 13 and costs 40/35/30/25 Force.
* Fire Destruction across a gap and sidestep it. Test close to a wall for self-damage. The host traces the center along the travel path at 36 m/s for up to 48 m. Direct hits deal 35/50/65/80. Splash falls off to zero at 7.5 m and requires a clear path. These travel and splash values are tuning choices.
* Deadly Sight spends 300 once. Each pulse checks facing, concealment, range and cover. The supplied table gives 3/6/9/12 hits and totals of 7.5/30/67.5/120. Its seconds row is for Mysteries of the Sith. Original DF2 timing remains unverified. The provisional interval is 0.5 s, giving 1.5/3/4.5/6 s.
* Hold and release Throw on an opponent within 40 m. Without loose props the HUD shows NO DEBRIS and no Force is spent. Attach scripts/player/force_debris.gd to server-owned RigidBody3D props with stable paths and collision shapes. Up to four visible props within 12 m launch at the target for 30 Force total. Cone half angles are 30/45/60/75 degrees. First contact consumes damage eligibility. Default speed is 34 m/s and damage is 32 per prop. Launch is replicated and damage is host-only. Placement, ongoing physics reconciliation, water effects and respawns belong to Phase 7.

## Verification

Use Godot headless with --script tools/test_force_dark.gd for scaling, interruption, impact, cover, ledge and dodge checks. test_force_network.gd runs two ENet peers and checks projectile flight, damage and owner knockback. Also run test_force_light, test_force_neutral, test_force_stars and test_run_jump headless and test_force_targeting with a display. Some fixtures report ObjectDB leaks at shutdown. Separate Windows machines and real network latency still need playtesting.
