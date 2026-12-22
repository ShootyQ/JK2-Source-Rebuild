# Concussion Rifle audio

* **Date** 2026-12-22
* **Dev** Codex
* **Branch** `feat/oasis-concussion` (pending merge)

## Changes

Primary uses concuss5.wav following the catalog fire1 cue. Focused fire uses concuss1.wav as a distinct alternate. Both play expl_09.wav at the hit point per exp_conc.snd. All three are cached and have synthesized backups if the local library is unavailable.

## How to try it

Select slot 8, fire both modes at a nearby wall and compare with shots into open sky. The impact should come from the wall and be quieter on focused hits.

## Verification

Headless rifle, audio fixture and ENet tests passed. The original recordings are local-only. Check the mix by ear with the extracted library.
