# Repeater base intervals

2026-12-23 · Codex · feat/oasis-concussion · Pending merge

## Changes

The supplied weap_repeater.cog output gives 100 and 300 ms base intervals. Kept primary and reduced secondary from 320 to 300 ms. The checker now excludes unrelated scripts and holster timing.

## Try it

Update both peers and select 0. Hold left mouse for singles or middle mouse for triple volleys. In three seconds each mode uses 30 cells.

## Verification and limits

Godot 4.7.2 on Linux passed the held-input test at 60 Hz for both buttons. Eight Python tests passed. The original script divides the interval by powerboost. The project has no corresponding firing multiplier, so this covers normal speed only.
