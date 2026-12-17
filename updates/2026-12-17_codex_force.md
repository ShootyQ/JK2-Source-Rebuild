# Force roadmap and multiplayer foundation

2026-12-17 · Codex · `feat/force-network`

Read the [master plan](../docs/force_powers.md) for scope and checks. The roadmap commit changes documentation only. Start with multiplayer reliability and keep gameplay tuning separate.

## Phase 1 implementation

The server owns ForceSystem. It validates the requesting peer, life, sequence, trained powers, energy, cooldowns and active timers. Remote requests resolve in physics. The host derives star strength and aim from the player, checks sight for direct targets and Deadly Sight, and runs damage, healing and refunds. Owners predict Jump and Speed. A rejected jump caps remaining upward speed at normal jump velocity.

Reliable state updates follow casts and defensive effects. Clocks and regeneration advance locally between corrections. Joining replicas request a snapshot and vitals. Death and respawn clear transient state. The movement owner receives a single impulse for Pull, Throw or Destruction.

## Verification

After importing in Godot, run:

~~~sh
godot --headless --script tools/test_force_network.gd
godot --headless --script tools/test_characters.gd
godot --headless --script tools/test_loading.gd
godot --headless --script tools/test_oasis_swimming.gd
~~~

The network test uses two loopback ENet peers with real player scenes, manually spawned and stepped to isolate Force behavior. It checks invalid ownership, build, replay, cooldown, energy, life, late join, cover, Pull, Absorb, Lightning, Blind, healing, prediction and respawn. A separate two-process lobby smoke test confirmed a client casting two-star Speed in Test Cavern.

On Windows both players should pull the same revision and press F5. Host and join the same map. Use a character with Lightning and Pull against one with four-star Absorb. Spend energy before absorbing Lightning, verify the refund, then check Pull after Absorb expires. Swap host roles and repeat.

## Remaining work

Test live latency and packet loss. The player still owns movement and view replication. Jump validation uses a short ground tolerance and corrections do not rewind position. Hold-to-lock targeting, original Pull and Throw mechanics, and Grip interruption remain later phases. Existing Godot shutdown leak warnings and the missing crossbow material during import remain separate issues.
