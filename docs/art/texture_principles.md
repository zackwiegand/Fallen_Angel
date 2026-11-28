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

## Where each rule lives (applied 2026-11-27 / 2026-11-28)
- Rules 1–3 (hue-shifted ramps, saturated midtones, cool ambient vs warm light): `tools/bake_tiles.gd` `_art_ramp`,
  map / room ambients, `LightKit.self_light` on characters.
- Rule 4 (legibility): base surfaces at 60% contrast (`BASE_CONTRAST`).
- Rules 5–6 (detail at edges, clusters): wall model (`blender/tiles/build_tiles.py` `dungeon_wall`): dark stones
  in clumps, more dark stones + chipped corners on the bottom and top courses, calm middle; hedge tops get sunlit
  clumps in small groups (`HedgeLite`); moss + contact shade along wall / hedge bases (`_edge_pass`); floors get
  faint world-fixed light/dark patches, dithered, darker = cooler (`shaders/floor_variation.gdshader`, set on every
  Floor layer at runtime by `LevelRoot._vary_floors`), so the tile repeat doesn't read as a grid.
- Rule 7 (AO / contact): every `PropModel` casts a stepped contact shadow round its footprint (`contact_shadow`,
  not for flat pieces); floor row under walls shaded.
- Rule 8 (top-edge highlights): `_top_edges` lifts each stone's top edge where it meets a darker joint (wall face,
  pillars); `_cap_lips` = lit front lip + sunk back edge on wall caps.
