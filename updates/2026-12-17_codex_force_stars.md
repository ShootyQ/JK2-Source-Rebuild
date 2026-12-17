# Force stars and alignment

2026-12-17 · Codex · `feat/force-stars`

![Dark Lord with eight stars remaining](../docs/art_reference/force_stars_screen.png)

## Changes

Click a standard power icon to invest, right-click to refund, or use the plus and minus buttons. Hover for requirements. Refunding the last aligned star frees the opposite side. At rank 8, maxing all four powers on one side grants the matching four-star bonus automatically. The editor and host derive it from the current allocation. Losing eligibility removes it.

Older mixed profiles retain their Light and Neutral stars under the original name. A separate Dark variant keeps Dark and Neutral. Missing power data loads as an empty allocation. Legacy ultimate purchases are recalculated without a star charge. Browsing ranks preserves the draft until you confirm any losses on Next.

## Verification

Pull on both PCs. Choose Character → Edit → Next → Force Powers. Try switching sides at rank 4. At rank 8 spend 16 Dark stars, add four Jump and four Speed, then use Back → Save. Reopen and check Deadly Sight, lower the rank and cancel the warning. Try the equivalent Light build on the other PC.

After Godot asset import, run each with `godot --headless --script` followed by the path.

- `tools/test_force_stars.gd` covers limits, legacy saves, refunds, rank warnings and bonuses.
- `tools/test_characters.gd` checks the 14 textures and character flow.
- `tools/test_force_network.gd` checks both bonus loadouts and Phase 1 behavior on loopback.

The automatic unlock follows the project proposal. Phase 3 covers targeting.
