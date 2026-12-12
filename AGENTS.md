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
python3 tools/sim/run.py          # server behaviour (97 checks)
python3 tools/sim/run_client.py   # HUD layout + Fx/Cutscene (356 checks)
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

## Art / design / VFX merge gate

Applies to every card that changes art, design or VFX. Read
[`docs/art-bible.md`](docs/art-bible.md) first; it is the spec.

1. **Start of work.** Every new worktree reads `docs/art-bible.md` before
   touching anything and follows it. Do not start from memory of an older copy.
2. **90% similarity gate.** `main` merge is blocked unless the card has both:
   - a composite score **>= 0.90**, measured on captures from the fixed-camera,
     fixed-lighting test map, as
     `0.35 * silhouette + 0.25 * proportion + 0.25 * color(DeltaE) + 0.15 * texture`
     (each term normalised to 0..1, DeltaE inverted so 1 = identical);
   - **3 Studio screenshots** attached to the PR / handoff (same camera,
     reference vs. result).
3. **15 kits, 3 waves.** Never implement all 15 kits at once.
   Wave 1 (5 kits) -> wave 2 (5 kits) -> wave 3 (5 kits). Each wave passes the
   gate above and is merged on its own before the next wave starts.
4. A gate failure is fixed in the same wave. It is not carried into the next
   wave and it is not waived by the author.
