# Light powers

2026-12-17 · Codex · `feat/light-powers`

## Try it

Pull the same commit on both PCs. Give a rank 8 character all 16 Light stars for Protection. Use Z/X to select and F to cast. Hold F to target Blinding and release with a lock.

* Heal after taking damage. The owner gets a flash and both peers receive updated health. Full health prevents spending.
* Switch weapons during Persuasion. Seeing should reveal the entire opponent. Concealment of bolts and detonators is determined at launch. Impact effects and explosions remain visible. The current combat system has no manual saber parry mechanic. Passive Protection still deflects bolts.
* Blind a Grip caster to release the victim. Seeing must precede Blind to prevent it. The white overlay leaves limited vision. Saber swings and self powers remain available. Ranged weapons, offensive casts and Pull are disabled. Blinding cancels a primed grenade without spending it.
* Absorb converts Grip, Lightning, Destruction and Deadly Sight damage first. Physical Throw damage bypasses Absorb. Grip can still immobilize and Pull remains blocked.
* Cast Protection with any positive Force balance. It spends up to 300 and grants the full rank 8 bonus of 200 hidden shields for up to 50 seconds. Bolt deflection lasts the entire timer. Reflected tails are cosmetic and deal no return damage.

## Tests and next steps

Run Godot headless with `--script tools/test_force_light.gd` or `tools/test_force_network.gd`. The first checks star scaling and actual bolt collision. The second uses two ENet peers. Also run test_force_neutral, test_force_stars and test_run_jump headless, and test_force_targeting with a display. Some fixtures report ObjectDB leaks on shutdown. Test on separate Windows machines for latency and feel. Phase 6 covers Dark powers. Full Light visual polish is scheduled separately.
