# Canyon Oasis waterfall and outflow

* **Date** 2026-12-15
* **Dev** Codex
* **Branch** `map/oasis-waterfall`

## What changed

Five overlapping jets accelerate over the lip. Animated streaks break up the edges. Soft mist and droplets rise over a foamy impact zone. A shallow channel follows the ground toward a triangle inside the existing pool.

## How to try it

1. Run `git pull` from the project root on main.
2. Open the project in Godot, press F5, select Canyon Oasis and start Solo Test.
3. Look from the waterline and the side. Follow the moving foam across the sandbar into the pool. The existing converted map can be reused.

## Verification

Godot 4.7.2 rendered the cascade and current with the Compatibility renderer on a temporary cliff. A separate test generated water triangles and verified channel overlap. Check the actual sandbar height, bank rocks and reeds on the locally converted map. The shallow channel is a visual effect. Swimming uses the existing imported water volumes.
