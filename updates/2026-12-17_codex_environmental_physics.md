# Environmental physics

2026-12-17 · Codex · `feat/oasis-physics`

## Playtest

Pull the same build on both PCs. Load the existing converted canyon_oasis or m10 scene. No reconversion is required. Select Throw with Z/X, hold F on an opponent near loose props and release. Try knocking debris into water. Hold F8 over a supply or the orange floodlight switch and release. Walking over supplies also collects them. A full inventory leaves the item available.

* The host samples the waterfall, spawn surroundings and floor triangles. It checks headroom and water, favors decks for crates and overhead cover for scrap and the switch. Available space determines the final count. The budget is six sandstone rocks, four crates, four fragments, thirteen supplies, one switch and six reusable hidden drop slots.
* Health and shields restore up to 25 each. Energy boxes and recovered Bryar or E-11 weapons grant up to 20 energy cells. This is a provisional amount. Death drops the equipped blaster. A missing weapon can be recovered even with full ammo. Power boxes give 24 cells for future repeater, crossbow and concussion weapons. Rail packs give three charges for the future rail detonator. Inventory caps are provisionally 300 energy, 300 power and 30 rail. Ammo meshes are procedural pending Meshy exports.
* Default debris return is 20 seconds after launch or displacement. Supplies respawn and drops expire after 25 seconds. Adjust these values and energy_per_box in oasis_interactions.gd. Up to four bodies launch per cast. Water entry uses pool footprints and broadcasts a spray and wave.

## Verification

Run `godot --headless --script tools/test_oasis_interactions.gd` for synthetic floor and water, supply, switch, death drop and respawn checks. test_force_network.gd adds two-peer Pull, late snapshots, motion and reliable rest. Force Dark, Light, Neutral, stars, movement, swimming and display targeting tests cover regressions. A temporary synthetic map also exercised automatic assembly. Some fixtures report ObjectDB leaks on exit. The locally extracted m10 geometry and two physical Windows PCs were unavailable. Check final placement, visibility and network feel there. Phase 8 covers HUD and inventory.
