# Force power icons

2026-12-17 · Codex · `ui/power-icons`

The [source sheet](../docs/art_reference/force_powers.png) groups Neutral, Light and Dark powers in three rows. Each row follows the in-game order from left to right. The editor loads [individual 256 × 256 PNGs](../assets/ui/powers) by lowercase power name. The screen remains a preview.

## Verification

Open Choose Character, edit a profile, advance to the model chooser and select Force Powers. Check that each label has its own icon and four visible diamonds. Run `godot --headless --script tools/test_characters.gd` after asset import to check texture loading and profile handling.
