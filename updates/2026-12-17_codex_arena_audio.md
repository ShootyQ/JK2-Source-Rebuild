# Arena audio

* Date 2026-12-17
* Dev Codex
* Branch `feat/arena-audio`

## What changed

* Added cues for all 14 Force powers, supplies, shield hits, pain, death and respawn.
* Added positional sound for other players, switches, returning pickups and debris splashes. Cover affects reverb and submersion filters SFX.

## How to try it

1. Pull the same revision on both machines. Reuse the local 8B catalog or run `py tools\extract_jk_sounds.py "C:\Program Files (x86)\Steam\steamapps\common\Star Wars Jedi Knight" --oasis` from the project folder.
2. Host Oasis and join. Cast Speed, take a pickup, fire at shields and health, then respawn. Check direction and distance on the other machine. Persuasion should silence the caster for affected listeners.
3. Walk indoors, dive for five seconds, surface and leave while submerged. Check that music stays clear and the next match starts dry.

## Follow-up

Headless checks use synthetic clips. Audition the rail pickup and activation cues for player and item respawns, chosen by catalog name. Tune levels after listening on both clients. No original audio is included.
