# Run and jump

2026-12-17 · Codex · `fix/normal-run-jump`

Hold Shift to reach the existing 11.2 m/s saber run. Walking uses 65% of that speed. Saved sprint bindings migrate to Run. Space jumps, swims up or breaches normally. These controls supersede the Phase 4 Shift and Space shortcuts.

Pull the same build on both PCs. Equip Jump and Speed and try Shift+Space before and during F6 Speed. Only explicit casts through F5, F6 or the selected power should use Force. Verify F5 still charges on hold.

Run `godot --headless --script tools/test_run_jump.gd` for the movement regression test. The Neutral and Oasis swimming tests cover related mechanics. Some headless tests report ObjectDB leaks at shutdown.
