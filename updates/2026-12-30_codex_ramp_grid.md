# Canyon Oasis ramp grid

2026-12-30 · Codex · feat/oasis-concussion · Pending merge

## Changes

All three arcs discharge immediately on activation and every second thereafter. Each 280 ms live window can deal 35 damage once to each player across the whole grid, including the operator. Normal shield and Force damage handling applies. The FX use a procedural mesh, forked blue filaments, sparks and spatial audio. Reduced Flashes dims the arcs and disables the pulsing lights.

## Try it

Update host and clients together. Load Canyon Oasis and press E within 3.2 m of the upper panel to arm or disarm. The binding is under Combat. Amber indicates off, cyan indicates live. The host reads the existing OBJ on load. No map conversion is required.

## Verification and limitations

The local m10 OBJ is absent from the shared checkout. Verify the printed Oasis ramp grid coordinates and all three pairs in the actual map. The detector scores metal slopes with nearby wall panels and mirrored port edges. Where three edge clusters cannot be resolved it uses 20%, 50% and 80% of the selected slope. If no slope and panel match, the map logs a warning and keeps the generic switch.

The synthetic ramp test covers timing, hits, clearance, switch range and disarm. The ENet test covers the late-join state and client switch. The broader Oasis interaction test still fails the same two split-ramp pickup centering checks seen in earlier runs.
