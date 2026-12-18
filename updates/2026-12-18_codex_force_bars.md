# Phase 8 — Force and equipment bars

* Date 2026-12-18
* Dev Codex
* Branch `feat/force-bars`

## What changed

The dual dials now flank two keyboard-driven rows. A gold border marks the selected weapon and the power assigned to F. The Force row shows learned powers, including the alignment bonus. Gold pips show stars. Cyan seconds show active time, amber decimals show cooldown, and dimmed powers with red borders indicate low energy. Active effects also appear at the upper right.

## How to try it

1. Update both peers, open Godot and let the new inventory SVG import.
2. Select a character with learned powers. Use 1–5 for weapons, hold 6 or G for a thermal, and press 7 or B for bacta. Slots 8–0 are reserved.
3. Use Z/X to cycle and F to cast. Direct shortcuts leave F selected. Hold Alt+1 for Jump, Alt+2 for Speed, Alt+3 for Seeing or Alt+4 to aim Pull. Release the number to commit an aimed power. Shift and Space still run and jump.
4. Try the appropriate alignment row below. Hold Lightning to channel. Use Settings → Force Powers to change a shortcut, including an Alt combination or spare mouse button.

| Key | Light | Dark |
|---|---|---|
| Alt+5 | Healing | Throw |
| Alt+6 | Persuasion | Grip |
| Alt+7 | Blinding | Lightning |
| Alt+8 | Absorb | Destruction |
| Alt+9 | Protection | Deadly Sight |

## Verification and next steps

Existing F5–F8 defaults migrate once and custom bindings take priority over the new 6 and 7 aliases. The host still decides casts and costs. The HUD uses server snapshots for shared cooldown, outgoing Grip and Deadly Sight. Displays can trail the host by network latency.

Run tools/test_force_bars.gd and tools/test_force_targeting.gd with a display for captured input. Use tools/test_force_network.gd for the ENet timer checks. Phase 9 covers Neutral visuals.
