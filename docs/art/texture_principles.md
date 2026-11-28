# Texture & environment art principles (research notes, 2026-11-27)

Sources: Raymond Schlitter's Pixelblog 43 "Top Down Tiles" and Pixelblog 1 "Color Palettes" (slynyrd.com),
Dead Cells "Giving back colors to cryptic worlds" art deep dive (gamedeveloper.com), Blendo Games "Skin Deep: Art
Density" (blendogames.com), 80.lv environment-art articles (focal contrast, AO).

## Rules we apply
1. **Hue-shifted ramps, never straight ramps.** Each material's tones shift hue along the ramp: shadows cooler
   (toward blue / purple), highlights warmer (toward yellow), ~10–20° per step, at most 20°.
2. **Saturation peaks in the midtones**, lower at the darkest and brightest ends; never bright *and* very
   saturated. Darker tones may carry more saturation than highlights.
3. **Punchy, saturated midtones even in grim places** (Dead Cells keeps a dark dungeon colourful). Warm light
   against cool shadow: torch / lamp light warm, ambient darkness cool blue-violet.
4. **Legibility hierarchy:** background (floors, walls) = soft transitions, low contrast; interactive pieces
   (doors, props) = mid contrast; threats + the player = highest contrast and saturation. The floor must never
   compete with characters (grey + blur test: characters pop, floor goes calm).
5. **80 / 20 detail density:** ~80% of a surface calm and flat, ~20% detail in tight pockets — at edges,
   borders, bases and corners (grime + moss where walls meet floor, a grass lip along paths, chips on block
   edges), not spread evenly.
6. **Clusters, not noise:** group marks into readable clusters (a few pebbles together, clumps of grass) and
   break regularity so the tile grid disappears.
7. **Ambient occlusion sells depth:** darken crevices (mortar, between stones), contact shadows where things
   meet the ground (wall bases, props), consistent light direction.
8. **Highlights on top edges** facing the light give volume; keep one light direction for every tile.
