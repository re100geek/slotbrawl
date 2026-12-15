# SLOTBRAWL PRD · M0 + M1 prototype

Status: M0 (combat / coins / one-round settlement + bots) and M1 (Spin Pop core)
implemented and verified headlessly. Target place: see `docs/PUBLISH.md`.

## 1. Goal of this milestone

Prove two things before spending on art or meta systems.

1. **M0 question:** is "coin rank = survival" fun as a fight objective?
2. **M1 question:** does the Spin Pop enrich the fight instead of interrupting it?

Everything below exists to be playtested; numbers are hypotheses (see GDD).

## 2. Player loop

1. Spawn on a pad in a circular arena with 7 other actors (bots fill empty slots).
2. Punch for coins (10% of the target's stack, min 1 / max 3), pick up field coins,
   hold the center machine for +1 coin/s.
3. While fighting, the spin gauge fills. At 100% press SPIN: 1.2s of reels during
   which you can move but not punch. The result applies a buff or a golden mode.
4. Perfect guards and clean streaks give reroll tokens: after the result appears,
   spend one to respin a single reel.
5. When the round timer hits zero, a 5s countdown runs; the two lowest coin stacks
   are dropped through the floor. Repeat until two players remain, then a 45s final.

## 3. Systems

### 3.1 Arena

| Item | Spec |
| --- | --- |
| Floor | Cylinder, radius 44 studs, Y=0; blueprint-gray |
| Rim | Neon ring, non-colliding, marks the edge |
| Coin machine | Center, radius 8.5 studs; +1 coin/s while occupied |
| Spawn pads | 8, radius 20 studs, evenly spaced |
| Shrink | Radius shrinks 2 studs per round beyond R1 (min 62% of the original) |
| Spectator deck | Platform above the arena behind the rim; eliminated players are moved there |
| Void | Below Y=-22 → −3 coins and respawn at center |

### 3.2 Movement and dash

- Default Roblox character controls; walk speed 16 before buffs.
- Guard scales walk speed to 60%.
- Dash: 3s cooldown, 62 studs/s impulse plus 8 up, 0.28s invulnerability; the
  direction comes from the humanoid's move direction.
- Speed buffs: pair +25%, triple +40% and dash-attack allowed.

### 3.3 Combat

| Rule | Value |
| --- | --- |
| Range / facing | 7.5 studs, dot ≥ 0.2 against the attacker's look vector |
| Attack cooldown | 0.36s |
| Combo | 3 hits, window 1.2s; the third hit is the knockback hit |
| Knockback | 28 / 54 studs/s, +6 for hitting the leader; vertical 10 / 18 |
| Guard | Hold up to 3s; walk speed 60% |
| Perfect guard | Guard pressed within 0.25s of the hit: attacker stunned 0.55s, defender +2 coins, +20% gauge, +1 reroll token |
| Normal guard | Blocks the hit, attacker's next attack delayed 0.2s |
| Hit stun | 0.25s invulnerability after being hit |
| Coin steal | 10% of the victim's stack, clamped to 1..3 (leader 4); shield buff scales it down |
| Flame burn | +1 / +2 extra coins lost on hit |
| Tokens | Perfect guard, 3 consecutive hits, or hitting someone mid-spin |

### 3.4 Coins

- Field: up to 18 coins, spawn 3 every 2s when below the cap.
- Pickup radius 4 studs (×2 / ×3 with the magnet buff), server-side check.
- Dropped coins on hit: `min(2, stolen)` coins fall near the victim and expire in 12s.
- Ring out: −3 coins, respawn at center.

### 3.5 Spin Pop (M1)

Gauge:

| Action | Charge |
| --- | --- |
| Hit an enemy | +6% |
| Being hit | +4% |
| Perfect guard | +20% |
| Coin pickup | +2% |
| Time | +1.5%/s |

Symbols (5 + star wild):

| Symbol | Pair (8s) | Triple (12s) |
| --- | --- | --- |
| Flame | ATK +30%, burn +1 | ATK +60%, fire burst |
| Speed | Move +25%, dash CD −40% | Move +40%, dash punch |
| Shield | Coin loss −50% | Coin loss 0, wider guard |
| Magnet | Pickup ×2 | Pickup ×3, steal drops |
| Bomb | Knockback +50% | AoE blast on the final hit |
| Star | Wild; 2 stars = jackpot | 3 stars = mega jackpot |

- Star weight by rank: top 2 **8%**, middle **12%**, bottom 2 **18%**.
- Jackpot: golden 10s (coins ×2, ATK +40%, +50% gauge instantly).
  Mega: golden 12s, +50% gauge, screen announcement.
- Blank: 3s small attack bonus and 50% of the gauge returned.
- Result is decided on the server with `Random.new()`; the client only animates.
- Reroll: after the result, one reel can be respun within 5s, up to 2 tokens held.

### 3.6 Round flow

| Phase | Length | Behaviour |
| --- | --- | --- |
| lobby | 6s | Bots spawn, everyone is teleported to pads |
| round | 60s (final 45s) | Active play, field events from R2 |
| settle | 5s | Countdown, the bottom two are marked |
| elimination | — | Marked players fall, then the next round starts |
| results | 9s | Winner announced, then back to lobby |

Tie-break: same coins → the player whose last coin gain is **later** ranks lower.

### 3.7 Bots

- Fill to 8 minus the number of humans.
- Think every 0.25s: nearest coin, or chase an enemy within 14 studs; attack at 6.2 studs.
- Guard chance 22% when a human is close; spin automatically at ≥96% gauge.
- Speed 15 studs/s, knockback resistance 0.7, kept inside the arena radius.

### 3.8 Field events (R2+)

Coin rain (10 coins), giant coin (+10 coin object), spin rush (+30% gauge to everyone).
3s warning banner, 14–20s cooldown, deterministic rotation for now.

### 3.9 Telemetry hooks (M0 stub)

`Fx` remote carries hit/steal/perfect-guard/spin outcomes to clients; the same
event names are the natural place to add analytics counters later.

## 4. Networking

| Remote | Direction | Payload |
| --- | --- | --- |
| `Action` | client → server | `attack` / `guard` / `guard_off` / `dash(direction)` / `spin` / `reroll(index)` |
| `State` | server → client | HUD snapshot at 5 Hz per player |
| `Spin` | server → client | reels, outcome kind, blurb, reroll window, tokens |
| `Fx` | server → client | hit, perfect, token, eliminated, jackpot, blast |
| `Announce` | server → client | round / settle / results / event banners |

Server validation: one action per 20ms per player, cooldowns and states re-checked
inside each service (dead, stunned, spinning, gauge).

## 5. Acceptance checks

- `tools/sim/run.py`: headless server run over arena, coins, combat, slot rolls and
  distribution (20k rolls per rank tier), reroll, settlement, results, restart, disconnect.
- `tools/sim/run_client.py`: HUD layout at 390×844, 844×390, 360×640
  (on-screen, ≥44px touch targets, no overlap between buttons and panels).
- `tools/build_rbxlx.py`: Rojo build + every script compared byte-for-byte.

## 6. Out of scope (M2+)

Lobby/teleport matchmaking, DataStore progression, cosmetics, spectator voting,
audio, real map art, mobile UI polish pass, spin preset selection at match start.
