# SLOTBRAWL (working title)

Toy robots brawl over coins in a retro arcade. Coins decide who survives, and a
wrist-mounted **Spin Pop** reels in buffs that you can bend with guard tokens.

Roblox · 8-player casual arena · mobile-first · Luau + Rojo.

This repository holds the **M0 + M1 prototype**: coin-brawl combat, round
settlement with eliminations, server-side bots, and the Spin Pop core
(3 reels, 6 symbols, reroll tokens).

## Prototype scope

| Area | Implemented |
| --- | --- |
| Arena | Gray-box circular arena, center coin machine, 8 spawn pads, spectator deck, shrinking floor per round |
| Movement | Roblox default character controls (mobile thumbstick / WASD), dash with brief invulnerability |
| Combat | 3-hit auto combo with knockback on the third, hold-to-guard with a 0.25s perfect guard window |
| Coins | Field spawns, pickup (server-side), 10% steal on hit (min 1 / max 3, leader 4), machine +1/s, ring-out penalty |
| Round flow | R1 → settle (5s) → bottom two fall → R2 → R3 → FINAL → results → next match |
| Spin Pop | Gauge (hits, being hit, perfect guard, pickups, time), 3 reels, 6 symbols, star wild, jackpot / mega jackpot golden mode, blank refund |
| Reroll | Perfect guard, 3 flawless hits, or breaking someone's spin grants a token; reroll one reel after the result |
| Bots | Fill to 8 players, coin-chasing / enemy-chasing AI, chance-based guard, auto spin at full gauge |
| Field events | Coin rain, giant coin, spin rush (3s warning, from R2) |

Not in this milestone: lobby server + teleport matchmaking, DataStore meta,
cosmetics, spectator voting, real art/audio.

## Layout

```
default.project.json          Rojo project
PROJECT.md                    start here — six questions, taste, document index
AGENTS.md · lessons.md        code rules · things not to do again
decisions.md · glossary.md    decisions with rejected options · one-line terms
src/ReplicatedStorage/Shared  Config (all balance numbers), SpinTable (symbols/weights)
src/ServerScriptService       Main.server.lua + Server/ services
src/StarterPlayer/...         ClientMain.client.lua + Controllers/ (HUD, input, reels, fx)
docs/GDD.md                   design document this prototype follows
docs/PUBLISH.md               build + Open Cloud publish steps
tools/                        syntax check, Rojo build, headless simulators, doc check
```

## Commands

```bash
python3 tools/check_lua.py        # every .lua file parses
python3 tools/sim/run.py          # headless server run (combat, coins, slots, rounds)
python3 tools/sim/run_client.py   # HUD layout (viewports, overlap, touch size)
python3 tools/build_rbxlx.py      # Rojo build -> build/slotbrawl.rbxl + script byte check
python3 tools/check_docs.py       # docs: paths exist, check counts, one scoring scale
```

Check counts are whatever the command prints — they are not repeated here, because
they change whenever a check is added (`tools/check_docs.py` fails if a doc disagrees
with the current output).

Publishing (Open Cloud) is documented in `docs/PUBLISH.md`; credentials live in
`.env.local`, which is never committed.

## Design notes

- The server owns every verdict: hits, coin transfers, spin results, eliminations.
  Clients send intents and render results.
- All balance numbers sit in `Shared/Config.lua`. The spin star weight is the only
  rank-dependent value (8% / 12% / 18%).
- Bots are anchored part models moved by the server instead of humanoid rigs, which
  keeps the judging code simple and cheap on mobile.
- No cash-like currency and no paid randomness: the arcade capsule theme avoids
  slot-machine visuals and keeps Roblox's paid-random-item policy out of scope.
