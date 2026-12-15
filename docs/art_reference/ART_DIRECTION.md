# Art Direction & Visual Target

![Canyon Oasis — Industrial Chasm Target](canyon_oasis_chasm.png)

This image (`docs/art_reference/canyon_oasis_chasm.png`) is our **official visual bar** for **JK: DF2 Multiplayer (Godot 4)**. Every map, shader, prop, weapon, and HUD element should aim for this cohesion and atmosphere.

---

## The 5 Visual Pillars

1. **Warm Amber vs. Cool Steel-Blue Contrast**
   * **Upper cliffs, pillars & catwalks:** Warm amber/orange grazing downlights and recessed floor marker strips.
   * **Deep chasms, industrial ceilings & recessed doorways:** Cool blue-cyan distance fog/haze and crisp cool-white/cyan doorway strip lights.
2. **Real PBR Surfaces + Triplanar UVs**
   * **Curved canyon cliffs:** Deep vertically striated rock with strong **Normal** & **Roughness** maps and `uv1_triplanar = true` so curved CSG/mesh walls never stretch.
   * **Industrial metal & catwalks:** Brushed/scratched steel (`metallic ~0.75–0.85`, `roughness ~0.25–0.45`) so warm amber edge lights and cool ceiling lights catch specular highlights.
   * **Catwalk flooring & trim:** Rusted metal grating + weathered yellow/black hazard stripes along ledge edges.
3. **Emissive Light Strips + Filmic Tonemapping + Bloom**
   * Use `ACES` or `AgX` tonemapping (`WorldEnvironment`) with subtle **Glow/Bloom** so tiny emissive LED rails, floor strips, glowing doorways, and lightsaber blades pop naturally.
4. **Laptop-Friendly Baked Lighting (`LightmapGI` + `ReflectionProbe`)**
   * Bake static bounce lighting with `LightmapGI` and place `ReflectionProbe` nodes in major rooms so the game hits **60 FPS on integrated laptop GPUs (Compatibility renderer)** while keeping rich reflections and indirect light.
5. **Sleek Glowing Cyan HUD**
   * **Bottom-left:** Cyan Jedi silhouette + green Health bar + cyan Shield bar with crisp numeric values.
   * **Bottom-right:** Cyan numeric Ammo readout + circular radar/Force mana dial.
   * **Top center:** Minimal translucent cyan bracket with Jedi Order crest and map title.
