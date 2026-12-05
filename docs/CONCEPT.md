# Concept art (v0.1)

Generated 2026-12-05 to set the visual direction for the M0/M1 prototype.
Both are concepts only — the in-game art is still the gray-box prototype.

| File | What it is | Source |
| --- | --- | --- |
| `downloads/slotbrawl/slotbrawl-hud-concept-v1.png` (1536×1024) | Mobile HUD layout concept: gumball logo, coin counter + rank ring, 3-reel spin pop widget with reroll counter, joystick, Punch / Guard / Dash / SPIN buttons | ForgeGUI (GUI, Cartoony, GPT Image 2, 1K). Free tier, so a faint ForgeGUI watermark remains bottom-right |
| `downloads/slotbrawl/slotbrawl-thumb-art.png` (1672×941) | Key art without text: toy robots brawling around a gumball coin machine | Pickle image generation |
| `downloads/slotbrawl/slotbrawl-thumbnail-1920x1080.png` / `-1280x720.png` | Same key art with the SLOTBRAWL title and tagline composited for a store thumbnail | Pillow (local) |

## What the HUD concept settles

- Top-left brand lockup (gumball machine) works; the game HUD itself does not need it.
- Coin counter and the rank ring belong together: players read "am I rich / am I safe" in one glance.
- The spin pop widget reads best as a small machine on the right with three big reels and a
  reroll token counter under them — this matches what `Controllers/Hud.lua` builds with emoji
  glyphs for now.
- Buttons: one big candy-red punch, a turquoise spin, blue guard and dash. Icons over words
  where possible for a 10–17 year old mobile audience.

## Gaps to close in M4

- Replace emoji reels with drawn icons (Roblox emoji rendering varies by device).
- The concept shows a `Rank 15` ring; the prototype shows live rank `2 / 6` — keep the ring,
  show rank text inside it.
- Watermark-free assets need a paid ForgeGUI plan or a local generation pass.
