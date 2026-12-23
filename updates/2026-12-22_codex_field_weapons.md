# Sequencer and Imperial Repeater

* **Date** 2026-12-22
* **Dev** Codex
* **Branch** `feat/oasis-concussion` pending merge

## Changes

* Use onesequencer.glb for the hand and surface placement. SequencerPickup.glb is the three-charge supply. RailGun (2).glb is the Imperial Repeater. Slot 5 keeps railgun-2K.glb.
* Added action bar icons, bindings, weapon cycling, backpacks, pickup respawn and Force Pull. The host validates shots, placements, triggers and damage, and sends active mines to joining players.
* The Oasis importer recognizes seqcharge and the layout uses original repeater rows. Older layouts get fallback sites when space permits.

## Try it

1. Pull the branch, run `python tools\oasis_stations.py` from the project root with the Steam game installed and let Godot import the models.
2. Slot 9 places a timed charge on a nearby surface (3 seconds). Middle mouse places a proximity charge. Clear the area within 1.5 seconds. Proximity charges also detect their owner and expire after 60 seconds. Limit 12 active per player.
3. Slot 0 fires the Repeater continuously or uses three power cells for a middle mouse spread. Both weapons start available like the other guns. Controls are rebindable.

## Verification and follow-up

Checked first-person renders. Field weapons, two-peer ENet, Rail, Concussion and six importer tests passed. The Oasis interaction suite still reports two existing split-ramp centering failures. Verify real m10 positions and audio locally. Timing, damage and fire rates are tuning defaults. Repeater fire falls back to rifle audio when reptfire.wav is absent.
