# SLOTBRAWL TODO

## Done (M0 + M1 prototype, 2026-12-05)

- [x] Rojo project, shared Config + SpinTable
- [x] Gray-box arena (floor, rim, coin machine, 8 pads, spectator deck, shrinking radius)
- [x] Server-authoritative combat: 3-hit combo, knockback, guard, perfect guard, dash
- [x] Coin system: field spawns, pickup, steal on hit, drops, machine bonus, ring-out
- [x] Round flow R1–R3 + final, 5s settlement, bottom-two elimination, results, auto restart
- [x] Spin Pop: gauge, 3 reels, 6 symbols, rank-weighted star, jackpot/mega golden mode, blank refund
- [x] Reroll tokens (perfect guard, 3 flawless hits, spin break) with one-reel respin
- [x] Bots that fill to 8, chase coins/enemies, guard, spin
- [x] Field events: coin rain, giant coin, spin rush (R2+)
- [x] HUD: coins, rank, danger colouring, board, timer, event chip, reels, gauge, tokens, reroll buttons
- [x] Mobile buttons (attack/spin/guard/dash) + keyboard (Z/X/C/Q), responsive for short screens
- [x] Headless server sim and HUD layout check (`tools/sim/run.py`, `tools/sim/run_client.py` — counts are the command output)
- [x] Rojo build with script byte check
- [x] Publish to Open Cloud place

## Next (playtest-driven)

- [ ] First 3 rounds with a real phone: check HUD reach, button size, camera height
- [ ] Tune star weights after the first 50 matches (start 8/12/18)
- [ ] Camera: slight tilt/look-down so the 78° FOV does not hide the rim
- [ ] Sound pass: punch, guard clang, reel stop, jackpot sting
- [ ] Replace emoji symbols with Roblox decal icons (Roblox emoji rendering differs by device)
- [ ] Guard feel: add a visible guard shield ring and a real "hold" affordance
- [ ] Bot difficulty presets (guard chance / reaction) instead of one setting
- [ ] Lose-vs-gain curve review: is 10% steal enough to feel threatening?

## Slot lock review leftovers (Gemini 4 Neon 95, branch t3/slot-lock-touch-hitbox @ 7ee71dc)

- [ ] Minor 1: after a roll ends, taps on the lock icon do nothing until the server `LockRollGrace` (2.6s) expires; a `lockKept` reel's text also rotates. Decide: show a disabled state or accept taps early
- [ ] Minor 2: `tools/sim/client_check.lua` S31e has an unneeded exception condition; tighten the assertion
- [ ] Minor 3: `Hud.pointInLockHit` returns early on `k <= 0`; drop or justify the guard

## M2 (next milestone)

- [ ] Lobby place + `TeleportService` reserved server matchmaking
- [ ] Spectator "cheer vote" for the next field event (server-resolved)
- [ ] DataStore profile: level/XP, preset unlocks, match history counters
- [ ] Spin presets (attack / mobility / defence) chosen in the lobby
- [ ] Leader crown + minimap exposure, leader-specific coin loss cap (already in Config)
- [ ] Match summary card with per-round rank history

## M3 (infra)

- [ ] `docs/tweak-panel.md` 구현: Studio 플레이 중 `/tweak` 오버레이 + Output 저장 블록(`TweakService.lua`, 게이트 A)
- [ ] Analytics counters: spin result distribution, perfect-guard rate, win rate by rank tier
- [ ] Mobile 60fps pass: lower coin/part counts, effect budget cap
- [ ] Localisation: English first, Korean strings kept separate
- [ ] Anti-cheat review: server rate limits per action, distance validation on dash
- [ ] Crash/edge cases: player leaving mid-settle, rejoin during a match, 1-player match

## Known limitations (prototype)

- Players who join mid-match watch from the spectator deck and enter next match.
- Bots are anchored parts, not humanoid rigs: no animations, no jumping.
- Field events rotate deterministically (no vote) until M2.
- No DataStore: a server restart resets everything.
