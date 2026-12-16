# Cinematic water, phase 1

* **Date** 2026-12-16
* **Dev** Codex
* **Branch** `map/cinematic-water`

## What changed

The shared pool and stream shader fades small ripples with distance and layers them over slow swells. Shallow bottoms catch moving light, deep water shifts toward emerald, and foam gathers in broken patches along the banks. The sky and canyon colors approximate reflections without an extra camera. Looking up while swimming reveals a rippled surface.

## How to try it

1. Pull main, open Godot and press F5. Select Canyon Oasis and start Solo Practice.
2. Pan across the pool from the high walkway. Check that highlights stay soft as you turn.
3. Walk to the bank, dive and look up. Check the transition back through the surface.
4. Try Test Cavern to see the same material in the stream.

## Verification and handoff

Godot 4.7.2 Compatibility software rendering covered a temporary stepped pool from above, at the bank and underwater. The waterfall overlap check and Test Cavern solo launch passed. Check the local Canyon Oasis conversion and hardware frame rate separately. Water volumes, waterfall geometry and walkways are unchanged. Sandstone slabs are phase 2.
