# Optional Canyon Oasis color maps

Godot loads one seamless color image per family when the map opens. Missing images use the shipped materials. PNG takes priority over JPG, then WebP.

| Name | Use |
| --- | --- |
| sandstone_albedo.png | Warm, fine sandstone grain within paving slabs. Leave out grout, tiles and borders because the shader draws the edges. |
| cliff_albedo.png | Secondary rock patches on cliff materials. Keep horizontal bedding and avoid strong repeating features. |
| sand_albedo.png | Secondary sandy patches on natural ground. Fine gravel or windblown grit works well. |

Use evenly lit, tileable color without baked shadows. Enable mipmap generation in Godot's Import panel, reimport and reopen the level. These are color variations only. Existing normals and collision stay in place.
