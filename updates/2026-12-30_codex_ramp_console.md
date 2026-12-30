# Visible ramp console

2026-12-30 · Codex · feat/oasis-concussion · Pending merge

## Changes

The detector used to skip the grid when no wall panel matched. It now accepts a metal slope without a wall panel and checks other slope materials for three pairs of ports. Original switch materials contribute to the score. A freestanding console at the upper left edge has illuminated strips and a camera-facing action label. Range and line of sight still apply from either side.

## Try it

Update both peers and reload Canyon Oasis. Face downhill, look left at the top and press E within 3.2 m of the amber console. Cyan means armed. No import required.

## Verification

The synthetic ramp test covers absent wall panels, unknown decking with matching ports, keyboard input, occlusion, range and damage timing. Rendered the console under Godot Compatibility. The actual local OBJ remains unavailable. Check the host's Oasis ramp grid log if placement differs on the generated map.
