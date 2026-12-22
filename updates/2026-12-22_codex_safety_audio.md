# Safety fire audio

* **Date** 2026-12-22
* **Dev** Codex
* **Branch** `feat/oasis-concussion` (pending merge)

## Changes

The focused shot plays the local concuss1.wav and a synthesized descending pulse on two dedicated SFX voices. Each pressure wave gets an attack 38 ms apart. The sound starts at the shooter even when the shot misses. Cover still produces no impact sound.

## How to try it

Select slot 8 with four or more power cells. Middle-click into the sky and then at a nearby wall after the cooldown. Check for the same firing cue in both cases.

## Verification

The audio test captures SFX samples with a silent recording. The rifle test checks both voices and identifies new impact players independently of when previous sounds finish. The user's original WAV and Windows mix are unavailable here.
