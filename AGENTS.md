# AGENTS.md

Working agreement for anyone (including AI coding agents) touching this repo.

## Ground rules

1. **Never edit `roblox-game/`.** That is a separate live game. This project is
   self-contained under `slotbrawl/`.
2. Keep every balance number in `src/ReplicatedStorage/Shared/Config.lua`.
   Symbol definitions and weights live in `SpinTable.lua`.
3. The server owns all verdicts. Clients may predict visuals only; never let a
   client decide coins, hits, spin results or eliminations.
4. No personal data in code, comments, docs or sample strings (names, school,
   addresses). Use neutral example names.
5. `.env.local` holds the Open Cloud key and is git-ignored. Never print it.

## Before you push

```bash
python3 tools/check_lua.py        # parse all Luau files
python3 tools/sim/run.py          # server behaviour (92 checks)
python3 tools/sim/run_client.py   # HUD layout + Fx/Cutscene (293 checks)
python3 tools/build_rbxlx.py      # Rojo build + byte comparison
```

All four must pass. Then publish per `docs/PUBLISH.md` and confirm the revision
on the Open Cloud API before reporting success.

## Code layout

- `src/ServerScriptService/Main.server.lua` — boot only (arena, remotes, players, heartbeat).
- `src/ServerScriptService/Server/*.lua` — one service per concern:
  `MatchService` (phases), `CombatService`, `CoinService`, `SpinService`,
  `EventService`, `BotService`, `Roster` (state), `ArenaBuilder`, `Net`.
- `src/ReplicatedStorage/Shared/*` — config + tables shared by both sides.
- `src/StarterPlayer/StarterPlayerScripts/` — `ClientMain.client.lua` and
  `Controllers/` (Hud, Input, Reels, Fx).

Module requires use `script.Parent` so the tree works both in Roblox and in the
headless harness.

## Testing notes

- The harness (`tools/sim/`) runs the real server modules under a small Roblox
  mock. `MatchService.update(dt)` is called directly; the mock does not fire
  `RunService.Heartbeat`.
- Advance time with `GAME.step(seconds)`; `os.clock()` is virtualised.
- Character spawn uses a 0.15s delayed teleport, so step past it before placing
  a player with `hrp.CFrame`.

## Style

- Tabs, Luau without type annotations (the harness parser is Lua 5.1 based).
- Guard every `pcall`-able Roblox call that touches instances that may vanish.
- Comment the *why* for balance decisions, not the obvious lines.
