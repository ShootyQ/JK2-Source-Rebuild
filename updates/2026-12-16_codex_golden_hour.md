# Golden-hour lighting and atmosphere

* **Date** 2026-12-16
* **Dev** Codex
* **Branch** `map/golden-hour`

## What changed

The converted map loader sets a lower amber sun, cool fill light and blue distance haze. The sky blends into a warm horizon. Basin dust fades over its lifetime and the waterfall mist responds to scene lights.

Three short rays sample static cover above the active camera every 0.15 seconds. Exposure rises and haze thins over 0.8 seconds under full cover. Low overhangs also count as cover. Ceilings higher than nine metres above the camera keep outdoor settings.

## How to try it

1. Pull main, press F5 in Godot and launch Canyon Oasis in Solo Practice.
2. Compare the sunlit upper walkway to the shaded wall across the pool. Look for dust near the water and mist at the waterfall.
3. Walk under a low roof, pause and return outdoors. Check that the sconces stay readable through the transition.

## Verification and handoff

Godot 4.7.2 Compatibility rendered a temporary converted ledge, roof and pool plus a separate waterfall fixture. A physics test checked intermediate exposure on entry and exit and the return to outdoor values. Waterfall overlap and Test Cavern solo launch passed. The solo test still reports two ObjectDB instances on shutdown. Verify the local Oasis conversion and hardware frame rate separately. This lighting applies to maps using the shared auto-collision loader.
