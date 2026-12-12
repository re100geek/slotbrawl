# SLOTBRAWL Art Bible

Every art, design and VFX card follows this file. Every new worktree reads it
first (see the merge gate in `AGENTS.md`). Numbers here are limits, not
suggestions. If a limit has to move, change this file in the same card and say
why.

Balance numbers stay in `Config.lua`. This file only covers look and feel.

## 1. Emission budget

Glow is the first thing that makes a scene unreadable. Spend it on purpose.

| Rule | Limit |
|---|---|
| Steady / sustained effects (auras, trails, idle glows, loops) | **0.2x** of the current brightness |
| Any single color channel on a steady effect | **max 0.55** (0..1 scale) |
| Pure white `(1,1,1)` as a steady neon | **banned** |
| Impact flash | max **2 frames**, cooldown **1.0 s** per source |

- "Current" means the values in the build before this card. Measure it, write
  the before/after in the PR.
- Impact flashes are the only place a channel may exceed 0.55. They may be
  white. They must not repeat inside the cooldown, even from different hits of
  the same source.
- No emissive material may sit on a surface that is on screen for more than a
  second unless it obeys the steady limits above.
- Prefer color shift and shape change over brightness to show intensity.

## 2. Target-centered VFX, three layers

The player has to see what happened to *them* and *who they hit*. Effects are
built in three layers, in this order of weight:

| Layer | Where | Size limit |
|---|---|---|
| 1. Caster | at the hand / weapon tip | radius <= **0.6 stud** |
| 2. Path | between caster and target | width <= **0.5 stud** |
| 3. Target | on the victim's torso | radius <= **2.4 stud**, ring <= **4.5 stud** |

- Most of the visual budget goes to layer 3. Layer 1 is a cue, layer 2 is a
  line of sight.
- **No large disc or cylinder under the caster's feet.** Ground decals larger
  than a footprint are for the victim's position, never the caster's.
- Telegraphs that warn a victim follow the same size limits and show where the
  hit will land.

## 3. Environment and trees

- **Two tree types only.**
  - Broadleaf: angular box clusters (blocky canopy on a box trunk).
  - Conifer: cone / triangle stack.
- Rock walls: low saturation. Sky: deep, not pale.
- Capture check on the fixed test map (see merge gate):
  - mean luminance **105 to 140** (0..255)
  - white pixels (all channels >= 250) **<= 8%** of the frame
- Props that glow follow section 1.

## 4. 15 kits: 5 motifs x 3 ranges

A kit is one motif at one range. 5 motifs x 3 ranges = 15 kits.

Motifs: **fist, katana, wind, beam, rock.**

Range grammar:

| Range | Read | Layers used |
|---|---|---|
| `contact` | hit happens at the caster, target reacts at once | 1 + 3 |
| `travel` | a visible projectile or wave crosses the gap | 1 + 2 + 3 |
| `line` | an instant straight cut or beam to the target | 1 + 2 + 3 |

Rules:

- **Names are original.** Do not use names, logos, or text from existing works.
- **Shape, motion and weapon props must make the source motif readable at a
  glance.** A katana reads as a katana: long single-edge blade, guard, wrap.
  A fist reads as a punch: wind-up, short fast arc, impact on the body. Do not
  hide the motif behind abstraction.
- Do not copy an existing work's exact models, textures, sprites or audio.
  Similarity is in the silhouette and the motion, not in ripped assets.
- Each kit lists, in its card: motif, range, layer sizes used, peak channel
  value of its steady parts, flash frames and cooldown.

## 5. Delivery

Art, design and VFX cards ship under the merge gate in `AGENTS.md`: a 90%
similarity score on the fixed test map, three Studio screenshots, and the
15 kits in three waves of five.
