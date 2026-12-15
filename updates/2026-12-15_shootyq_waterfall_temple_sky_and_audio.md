# Update: Canyon Waterfall, Jedi Temple Reliefs, Star Wars Sky Vista & OG JK Audio System

- **Author:** ShootyQ (+ AI)
- **Date:** 2026-12-15
- **Area:** Canyon Vista / Audio Pipeline / Player SFX

## How to Pull OG JK: DF2 Sounds Locally (for Bear & ShootyQ)
Run this once from the repo root (extracted `.wav`s go into gitignored `assets/audio/jk/`):
```bat
python tools\extract_jk_sounds.py "C:\Program Files (x86)\Steam\steamapps\common\Star Wars Jedi Knight"
```
Then press **F5** in Godot — sounds load automatically with zero `.import` issues!

## What Was Done
1. **OG JK: DF2 Sound Extractor + Zero-Import WAV Loader** (`tools/extract_jk_sounds.py`, `scripts/audio/jk_audio.gd`, `scripts/player/jk_player.gd`):
   - Extracts lightsaber ignite/hum/retract/swing, footsteps, Force Jump, Force Speed, water splash, underwater loop, canyon wind, and waterfall ambient from local Steam `.GOB`s.
   - Pure GDScript `JKAudioLoader` supports both classic 1997 8-bit unsigned PCM and 16-bit PCM WAVs with automatic looping.
2. **Cliffside Desert Waterfall + Mist + 3D Audio** (`scripts/maps/oasis_vista_features.gd`):
   - Multi-tier sandstone waterfall cascading down the canyon bowl wall into the lower oasis, complete with drifting mist particles and 3D spatial waterfall sound.
3. **Carved Ancient Jedi Temple Reliefs** (`scripts/maps/oasis_vista_features.gd`):
   - Monumental sandstone temple arch bays (fluted pillars, stepped lintels, carved Jedi saber-crest obelisk, and warm golden-amber uplights) embedded along the curved canyon bowl wall.
4. **Star Wars Sky & Ridge Vista** (`scripts/maps/oasis_vista_features.gd`):
   - Weathered moisture vaporator + parabolic comms dish tower silhouetted on the upper canyon ridge.
   - Cruising Corellian freighter + tri-wing escort shuttle with glowing blue ion engines orbiting high across the desert sky.
