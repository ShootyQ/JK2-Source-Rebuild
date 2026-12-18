# Crossbow hold and ricochet

* Date 2026-12-17
* Dev Codex
* Branch `fix/crossbow-hold`

## Changes

The local charge channel loops bcchargeup.wav, falling back to a hum without the library. Secondary bolts now recognize CSG walls as well as static bodies.

## Playtest

1. Hold primary on slot 4 for several seconds. Confirm sound continues at x5 and stops on release or weapon switch.
2. Fire Mouse 3 diagonally at a Test Cavern wall. Expect two reflections and then an impact. Primary remains straight.

## Verification

The real cavern wall regression failed before the change and passed afterward. Crossbow, game audio and ENet tests passed headlessly. The original clip still needs a listening check with a local library.
