# Update: Classic Desert Oasis Mountains, Stratified Rock Shader & Oasis Palms

- **Author:** ShootyQ (+ AI)
- **Date:** 2026-12-15
- **Area:** Shaders / Environment / Canyon Oasis Visuals

## What Was Done
1. **Stratified Canyon Rock Shader** (`shaders/canyon_rock.gdshader`):
   - World-space triplanar projection + warped horizontal geological sandstone strata (eliminates repetitive wallpaper tiling).
   - Automatic slope blending (flat ledges gather sunlit desert sand; steep walls show craggy layered sandstone).
   - Automatic wet waterline darkening & oasis moss hugging the exact oasis pool water height (`water_level_y`).
   - Distance-faded normals so far canyon walls and mountains have zero shimmer on Intel UHD / OpenGL 3.3.
2. **360° Classic Desert Oasis Vista** (`scripts/maps/oasis_environment.gd`):
   - Inner ring of towering stratified canyon mesas & ridges surrounding the playable arena.
   - Outer distant desert mountain range fading into golden canyon haze.
   - Sculpted rim rock outcrops breaking up the straight 1997 wall tops.
   - Stylized oasis palm trees leaning gracefully over the sunlit canyon rim.
3. **Classic Desert Sky & Lighting** (`scripts/maps/auto_collision_map.gd`):
   - Vivid cobalt-azure sky zenith fading to warm golden horizon, plus cool sky-blue ambient bounce so shadow-side cliffs show rich detail instead of muddy black.
   - Distinct rock shader palettes mapped across `14clif2a`, `14clif2b`, `14clif2c`, `14frock1/2`, and `00cglyf1`/`00wglyf2`.

## Next Recommended Tasks
- Lightsaber directional swings + clash sparks + Force Push
- Classic Bryar Pistol / E-11 Stormtrooper Blaster + ammo HUD integration
- First multiplayer playtest session with Bear!
