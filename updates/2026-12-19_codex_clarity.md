# Canyon clarity

* Date 2026-12-19
* Dev Codex
* Branch `fix/canyon-clarity` pending merge
* Backup `backup/pre-clarity-3ede362`

## Changes

The project renders 3D at native resolution. Canyon materials use 8× anisotropic filtering and mipmaps on the existing 20 stone and industrial texture maps. Outdoor fog density fell from 0.0028 to 0.0008 and sheltered density from 0.0010 to 0.0003. The sky has tighter sun halos and the environment uses less scatter and bloom. Exposure and the stone blend are unchanged.

## How to try it

Let Godot finish importing, then look along the upper walkway toward the waterfall and enter a covered passage. Check distant wall contrast and floor detail while moving.

## Verification and follow-up

Godot 4.7.2 Compatibility rendered matched views of a sample floor and cliff. The distant cliff showed stronger contrast. Runtime checks confirmed native scale, 8× filtering and mipmaps. Stone blending and swimming tests passed. The swimming test logged two leaked objects on exit. The full locally converted map was unavailable. Check laptop frame rate because native rendering draws about 78% more pixels than 75% scale.
