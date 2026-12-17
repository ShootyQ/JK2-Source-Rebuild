# JK DF2 Remaster — Force powers master plan

Keep the gameplay values players remember. Modernize presentation and make multiplayer consistent. Defer balance experiments until ShootyQ and Bear have played the faithful version together.

Use the supplied [StrategyWiki Powers reference](https://strategywiki.org/wiki/Star_Wars_Jedi_Knight:_Dark_Forces_II/Powers) for documented values. Distinguish campaign and Mysteries of the Sith rules from DF2 multiplayer. Keep expansion powers separate. The team’s multiplayer rules below take priority. Open questions are proposals, not historical claims.

Ship one playable phase at a time. Record tests and remaining limitations in updates, then push independently. Preserve existing saves, Windows support, Godot Compatibility rendering and Canyon Oasis performance. Check solo, host and joining player throughout. Warm effects during loading to avoid first-use stalls.

## 1. Multiplayer foundation · Large

- Have the host identify the caster from the connection and validate life state, equipped stars, energy, frequency, aim and targets. Reject duplicate or unauthorized requests.
- Let the host determine cost, healing, damage, timers and status effects. Reconcile predicted local movement and feedback with authoritative state.
- Synchronize energy, Absorb refunds, bonus shields, buffs, blindness and Grip. Deliver knockback to the peer controlling movement.
- Clear temporary state on death and respawn. Restore active effects for late joiners.
- Verify identical outcomes in both attack directions, including energy, health, shields and remaining durations. Keep balance unchanged.

## 2. Character editor and stars · Small

| Rank | Title | Force | Regen/s | Stars |
|---|---|---:|---:|---:|
| 0 | Uninitiated | 0 | 0 | 0 |
| 1 | Initiate | 50 | 0.5 | 3 |
| 2 | Learner | 100 | 1 | 6 |
| 3 | Apprentice | 150 | 1.5 | 9 |
| 4 | Journeyman | 200 | 2 | 12 |
| 5 | Charge | 250 | 2.5 | 15 |
| 6 | Disciple | 300 | 3 | 18 |
| 7 | Jedi Master / Primarch | 350 | 3.5 | 21 |
| 8 | Jedi Lord / Dark Lord | 400 | 4 | 24 |

Four stars per standard power. Neutral stays available throughout. The first Light or Dark investment locks the opposite side at every rank. Refund all aligned stars to switch sides while keeping Neutral. A rank 8 build can spend 16 on either side and eight on Neutral, for example four Jump and four Speed.

**Phase 2 project rule** — at rank 8, all 16 Light or Dark stars grant four-star Protection or Deadly Sight respectively. This bonus is free and recalculated by the host. The other eight stars remain available for Neutral powers. Original multiplayer unlock requirements remain unverified.

Support legacy saves and warn before rank changes discard stars. Add icon click and right-click assignment alongside plus/minus, locked reasons, hover details, an alignment indicator, luminous diamonds and dedicated ultimate art. Test save, reload, refund, side switch and rank changes.

## 3. Targeting · Medium

- Instant — Jump, Healing and Destruction.
- Ongoing — Speed, Seeing, Persuasion, Absorb, Protection, Lightning and Deadly Sight.
- Targeted — hold Pull, Blinding, Throw or Grip, track an eligible target with pulsing concentric rings and release to cast. Cancel invalid locks.

Use side-colored confirmation and range feedback. Check sight, range, living targets and self exclusion on the server. Test both cameras around cover. Allow future NPC and object targets.

## 4. Neutral mechanics · Medium

- Jump costs 20. Tap for maximum height or hold for control up to two seconds. Preserve momentum, surface breaches and vertical Force jumping during Grip. Test landing and ceiling damage.
- Speed costs 20 for 8/10.5/13/15.5 seconds. Scale walking, running and swimming, preserve air control, prevent stacking and check high-speed impacts.
- Pull costs 20 at 10/15/20/25 m. Replace player yanking with disarming eligible weapons, collecting items and operating switches. Exclude sabers and verify Absorb interaction. Connect objects in phase 7.
- Seeing costs 30 for 10/15/20/25 seconds. Reveal hidden opponents and destructible walls, provide night vision and prevent new blindness. Existing blindness persists. Prepare character, object and projectile markers for a future automap.

## 5. Light mechanics · Medium

- Healing costs 200 and restores 20/40/60/80 HP up to 100. Skip at full health. Verify remote healing and feedback.
- Persuasion costs 250 for 10/20/30/40 seconds. Hide body, weapons, blade and shadows consistently. Check attack visibility and blocking. Seeing reveals the caster.
- Blinding costs 100 at 20/30/40/50 m for 5/8/12/16 seconds. Retain limited sight and blind saber swings. Test preactivated Seeing and interruption of Grip.
- Absorb costs 200 for 5/10/15/20 seconds. Convert 25/50/75/100% of eligible Force damage into energy. Grip still immobilizes. Check Pull and exclude physical debris absent evidence otherwise.
- Protection costs 300 with below-cost activation. Keep hidden temporary shields (+75/150/200/200) and deflect bolts even after depletion. Verify multiplayer strength and duration.

## 6. Dark mechanics · Large

- Throw costs 30 at 40 m. Widen the debris cone with stars. Require nearby movable debris and remove conjured rocks.
- Grip costs 50 at 10 m. One victim per caster for 2/3/4/5 seconds. Deal 3×5, 5×10, 7×15 or 9×20 damage. Block movement and normal jumping, allow turning, attacking and vertical Force Jump. Release on caster damage, blindness, lost sight, death or disconnect.
- Lightning hits one visible target within 10 m while held. Spend 40/35/30/25 per 13 damage every 0.32 seconds. Stop on insufficient energy. Verify Absorb and rapid tapping.
- Destruction costs 200 for 35/50/65/80 damage. Synchronize a dodgeable projectile and resolve blast damage and knockback on collision. Test walls, cliffs and self-damage.
- Deadly Sight costs 300. Hit visible enemies within 40/50/60/70 m for up to 7.5/30/67.5/120 each. Verify DF2 duration and tick timing independently of expansion tables.

## 7. Environmental physics · Large

Throw loose rocks, small boxes and metal fragments. Pull weapons, health, shields and dropped equipment. Activate compatible switches. Place sandstone around the waterfall, cargo on industrial platforms and scrap in tunnels as assets arrive. Explosive barrels are optional later additions.

Use server ownership, sleeping bodies, simple colliders, bounded simultaneous debris and configurable respawn. Verify impact timing, water splashes and consistent trajectories across peers.

## 8. HUD and inventory · Medium

Keep dual dials. Show selected icon, stars, actual cost, energy and insufficient-energy feedback. Cycle with a fading bottom-center icon strip and animated selection. Respect rebound keys. Show active icons and countdowns at top right. Test long names and smaller resolutions.

## 9. Neutral visuals · Medium

Add Jump dust, launch distortion, large breach splashes, droplets and rings. Give Speed subtle FOV changes, peripheral streaks and shallow-water wakes. Show directional Pull motion and weapon rotation. Improve Seeing contrast and highlight detected secrets and characters.

## 10. Light visuals · Large

Draw green-gold healing energy inward. Use refractive Persuasion with sparkles and a revealed silhouette. Fade Blinding gradually with reduced-flash settings. Bend incoming energy toward Absorb. Swirl green particles around Protection and ripple at individual bolt impacts.

## 11. Dark visuals · Large

Give tumbling debris material-specific dust and impacts. Show Grip struggle and immediate release. Branch Lightning from fingers with bounded dynamic lights, sparks and water reflections. Light the canyon with Destruction plasma, shockwaves and water impacts. Use glowing eyes and simultaneous visible target effects for Deadly Sight.

## 12. Third-person animation · Large

Share humanoid clips between Bear and Carlson. Build forward cast, grasp, throw, channel, two-handed release, healing, defense, concentration, eye attack, enhanced jump, sprint and victim reactions. Blend with running, strafing and equipped weapons. Check all transitions remotely.

## 13. First-person hands · Large

Inspect existing Meshy skeletons before Blender edits. Check finger joints, thumbs, wrists and elbows. Share animations where possible. Keep right-hand weapons visible during compatible left-hand reach, grasp, palm and channel gestures. Align fingertip effects in both views.

## 14. Audio · Medium

Preload activation, sustained loops, impacts, expiration, failed casts and insufficient-energy cues. Verify spatial positioning, underwater filtering, canyon and tunnel reverb. Check first-use latency and clean loop shutdown.

## 15. Optimization and final verification · Medium

Pool frequent effects and projectiles, warm shaders, cap lights, reduce physics queries and player scans, profile network traffic and offer scalable effects. Measure frame time and memory on integrated graphics during repeated casts.

| Scenario | Pass condition |
|---|---|
| Swap host and client attackers | Same costs, damage, durations and recovery |
| Simultaneous Grip and interruptions | One victim per caster, prompt release |
| Lightning vs Absorb | Matching restored energy |
| Blasters vs Protection | Consistent deflection after shield loss |
| Seeing vs Persuasion and Blinding | Correct visibility and activation order |
| Death, disconnect, respawn and late join | No stale effects or missed active state |
| Throw near water | Physical contact and splash agree |
| Repeated full matches | Stable memory, frame times and network use |

For Windows testing run `cd /d "C:\Dev\JK2-Source-Rebuild"`, then `git pull`. Open project.godot and press F5. Use matching revisions for Host and Join.
