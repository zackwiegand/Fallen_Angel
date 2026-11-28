# Buck'n Cluck Land (park map) — plan + progress log

Started 2026-11-26 (evening). Work runs in two parallel tracks (Blender models / Godot code). If usage runs
out, continue from the **Status** checkboxes; each track also logs details in its own section below.

## User decisions (2026-11-26)
- Park name: **Buck'n Cluck Land**. Boss: **Buck**; his chickens are his **Clucks**.
- Enemies: **chickens (hens) and roosters**. Same behaviour; the only difference is the rooster's red comb
  ("mohawk") (+ wattle / tail colours are fine). Passive: waddle, peck, cluck. Attack: flying ninja kick at the
  player, who dodges it. Kick shout "baa caaawk", synthesized (SfxSynth, no audio files).
- Buck: **no boss fight yet**, just stand him somewhere in the map (idle). Circus tent = tomorrow.
- Guitar name idea: "Goobson" (white guitar with red arcade buttons; Buck's drop, later).
- Stretch: **roller coaster** — 3D carts + track built from multiple pieces the user can assemble in the editor.
- Stretch: **sky buckets** (gondola ride) across the park; the buckets are **chicken buckets**. Modelled in Blender.
- Models in Blender (same 3D → pixel pipeline), Godot code in parallel.

## Status
Blender track (fork agent):
- [x] chicken + rooster model, clips, GLBs (`blender/enemies/chicken.py`)
- [x] visual check tool (`tools/chicken_shots.gd`)
- [x] Buck model + idle (`blender/enemies/buck.py`)
- [x] roller coaster pieces (`blender/park/coaster.py`)
- [x] sky bucket (chicken bucket) + cable tower (`blender/park/sky_bucket.py`)

Godot track (main session):
- [x] `EnemyRig` base (generalise `GremlinRig`), gremlin unchanged
- [x] chicken body + brain + kick + sounds (`scripts/enemies/chicken*.gd`), scenes hen / rooster (+ `hen_spawn` / `rooster_spawn` markers)
- [x] tests `tools/test_chicken.gd` (all pass)
- [x] Buck NPC scene placed in the map (`scenes/park/buck.tscn`, on the stage; watches + shreds near the player)
- [x] park map `scenes/park.tscn` (tileset: grass, dirt paths, plaza, fences) + main loads it
- [x] coaster pieces as editor scenes + cart ride; sky bucket line (`tools/test_rides.gd`)

## Chicken contract (both tracks rely on this)
Script `blender/enemies/chicken.py` (copy gremlin.py's shape, exec enemy_common.py) builds two variants with one
rig and the same clips:
- `assets/enemies/chicken/hen.glb`, `assets/enemies/chicken/rooster.glb` (+ `blender/enemies/chicken.blend`).
- Biped bird, faces -Y, left = +X, ground z = 0, `root` bone at origin. Bones include `head` and the legs
  (`thigh/shin/foot.L/R`), wings `wing.L/R`, `tail`.
- Size: head top ~0.75 m (gremlin is 0.78 m to the horn tips), chunky round body, thick legs, big beak; the
  rooster's comb adds ~0.12 m. Readability first (value contrast on any ground).
- Materials (names → `Toon.PALETTE`, emissive → `Toon.EMISSIVE`): `HenFeather` (cream white), `RoosterFeather`
  (russet orange), `RoosterTail` (dark green-black), `ChickenBeak` (yellow-orange: beak + legs), `ChickenComb`
  (red: rooster comb + wattle), `ChickenEye` (emissive evil red).
- Clips (seconds; event times mirrored in `ChickenRig.ANIM_EVENTS`):
  - `idle` 1.6 loop — head bobs/looks, cluck bob
  - `walk` 0.6 loop — waddle, head bob. Print WALK_SPEED (m/s) → `ChickenRig.WALK_SPEED`
  - `run` 0.36 loop — wings half out, fast. Print RUN_SPEED → `ChickenRig.RUN_SPEED`
  - `peck` 0.8 one-shot — beak hits the ground at 0.35 s (`peck`)
  - `crow` 0.9 one-shot — alert: chest out, wings flap, beak open; shout at 0.2 s (`crow`)
  - `kick` 1.1 one-shot — crouch + wings up (0–0.3), launch at 0.30 (`kick_launch`), airborne flying kick feet
    first (body leans back, kicking leg extended forward, root rises to ~0.5 m) until landing at 0.75
    (`kick_land`), recover to 1.1. In place horizontally: the game moves the body during the flight.
  - `hit` 0.4, `death` 1.0 (holds the last frame).
- 64 px canvas must fit the kick (check cropping).

## Godot design (chicken)
- `scripts/enemies/enemy_rig.gd` (`EnemyRig`): the SubViewport/camera/outline/event-track machinery from
  GremlinRig, configured by the subclass (scene, canvas, looping clips, events). `GremlinRig extends EnemyRig`,
  `ChickenRig extends EnemyRig` (variant = hen / rooster GLB).
- `scripts/enemies/chicken.gd` (`Chicken`, CharacterBody2D) + `chicken_states.gd` (HFSM like gremlin's):
  calm (idle / wander / peck) → notice → crow ("baa caaawk") → combat: approach to kick range → windup
  (telegraph, aim locked at the player's position) → flying kick (dash along the locked line; hits the player
  once if they're still there — dodge = step aside) → land + recover (vulnerable) → back off / circle → repeat on
  cooldown. Hurt / dead interrupts; respawn at marker like gremlins. Uses AttackTokens (melee) so a flock
  takes turns.
- Sounds: `SfxSynth.cluck()`, `SfxSynth.crow()` ("baa caaawk"), played from the chicken.

## Blender track log
(fork agent appends here: what was built, numbers like WALK_SPEED, problems, what's next)
- Chicken done (commit dfff308): `blender/enemies/chicken.py` → hen.glb / rooster.glb (+ chicken.blend = rooster).
  Contract followed exactly (clips, durations, events). WALK_SPEED 0.444 m/s, RUN_SPEED 2.083 m/s. Extra bone
  `beak_lo` (opens on crow / peck / hit / death). Head top ~0.73 m, rooster comb to ~0.86 m. Hen uses `Ebony`
  (brows) too. Rooster hackle ruff uses `ChickenBeak` (golden). 64 px canvas: 0 cropped frames (all clips × 8
  facings × 13 samples). Death = keels over onto its side with stiff legs sticking out.
- `tools/chicken_shots.gd -- <dir>` (window): has its own tiny renderer (doesn't need ChickenRig): sheet, motion,
  crop check, scale shot (frees World/Enemies first).
- Buck done (commit 5254463): `blender/enemies/buck.py` → assets/enemies/buck/buck.glb (+ buck.blend). Bucket top
  ~3.2 m. Clips `idle` 3.2 s loop, `shred` 0.8 s loop, no events. 128 px canvas, cam target 1.5 m: 0 cropped.
  Bucket fix after the main session's report: 8 wide stripes (red one dead centre front), taller, tilted back 26°
  (BUCKET_TILT), brighter BuckRed, dark inside now a thin sliver. Materials BuckSuit/Mask/Glove/Red/White,
  GoobsonWhite, emissive BuckButton (+ Ebony, Chrome). Bones: `guitar` (child of spine), hands IK'd to it.
- **User (mid-session): Buck should be very big, 2-3 storeys tall relative to the rocker; the camera can zoom out
  for scale. "Save for later".** Easiest: keep the GLB, scale the model in BuckRig (`_model.scale`, ~2.5-3x → ~8-9 m)
  with a matching canvas (~384 px, cam target ~4.5 m) — or add a BUCK_SCALE to buck.py. Needs the camera zoom-out.
- `tools/model_shots.gd -- <dir> <name> <res://x.glb> <canvas> <cam_y> [clip:phase ...]` (window): any GLB, 8
  facings, crop check, scale shot. Note: model rotation 0 = facing the camera.
- Coaster done (commit fc6ce46): `blender/park/coaster.py` → assets/park/coaster/{straight, curve_left, curve_right,
  slope_up, slope_down, station, support, car_chicken, car}.glb (+ blender/park/coaster.blend). **COASTER CONTRACT**
  (header of coaster.py): square ground cell 1.9492 m = 52 x 32 game px (2 tiles deep, 3.25 across; editor grid
  52 x 32); piece origin = cell centre on its ground; entered at the +Y (Blender) / -Z (Godot) edge travelling
  toward the camera when unrotated; Empties `in` / `out` at rail top, their Godot +Z = travel direction; H0 0.55 m
  rail top; LEVEL 0.9 m per level (slope_up exits +1, slope_down enters +1); `post0`, `post1`.. Empties at the
  feet (y = 0) of the piece's own posts → stack k `support.glb` (one LEVEL tall, origin at its foot) under them
  for a piece at level k. Cars: origin = car centre at rail top on the centre line, facing travel (+Z Godot),
  CAR_GAP 1.15 m between car origins. Chaining (see tools/coaster_shots.gd): `rot.y = atan2(h.x, h.z)` -
  `atan2(in.basis.z.x, in.basis.z.z)`, `pos = prev_out - basis * in.position`; first `in` at y = H0.
  A curve_left turns toward +X for a rider travelling +Z (screen right when coming toward the camera).
  No Godot gameplay side written (placement scenes / ride are the main session's).
- `tools/coaster_shots.gd -- <dir>` (window): 12-piece closed circuit with supports + cars, 0.0000 m gap; per-piece
  sheet × 4 rotations.
- Sky buckets done (commit 9c36ecc): `blender/park/sky_bucket.py` → assets/park/sky_bucket/bucket.glb, tower.glb
  (+ sky_bucket.blend). **SKY BUCKET CONTRACT** (header of the script): bucket origin = bucket bottom centre, Empty
  `cable` at the grip 2.3 m above it (hang the bucket so `cable` sits on the cable line); chicken face on its front
  (Godot +Z). Tower origin = base centre; Empties `cable` (+X wheel) and `cable_return` (-X wheel), 6.2 m up, 2.0 m
  apart (deviation: the contract had one `cable` on the tower; `cable_return` added for a looping ride).
  Tower is ~131 px tall on screen → render in a >= 192 px canvas (checked at 224 px, cam target 3.3 m: no crop);
  bucket fits 96 px (cam target 1.2 m). Materials: Coaster*, Chicken*, Ebony, Chrome (all in Toon already).
  No Godot side written (cable line / ride = main session).
- **Bug fixed in Buck too** (same commit): bucket stripe quads were inside out (recalc_face_normals on loose
  faces), so the game showed the inside of the far wall. Buck's front stripes now really are the front.

- Round 2 (track A): GIANT BUCK (cbf6c8d): modelled at human size, export rig scaled GIANT 2.5 -> bucket top ~8.2 m
  (3.4x the rocker). BuckRig needs canvas 256 px, cam_target_y 4.0 m (0 cropped, 8 facings, idle + shred). Bucket =
  upside-down striped helmet (12 stripes, red lid) pulled to the brow; white mask with eye holes / nose / mouth
  shows under the rim. Guitar G 1.8; hand IK corrects the wrist target until the PALM sits on fret / strum.
  Stage note: at 8 m he towers over the 128 px-wide stage art; the Godot side may want a bigger stage or none.
- FATTER CLUCKS (c3d6a77): round breast + rump spheres, deeper belly, short thick neck; contract unchanged.
- SKY BUCKET LOGO (this commit): flat wrapped emblem (dark badge, white head, red comb/wattle, yellow beak, eye);
  no 3D beak, no comb over the rim. Contract unchanged.

- Track B, round 2 (booths + 3D props): `blender/park/park_common.py` (shared park materials/helpers + STATIC PARK
  MODEL CONTRACT: origin = footprint centre on the ground, front = Blender -Y = glTF +Z, collision = ground AABB),
  `blender/park/booths.py` -> `assets/park/booths/booth_{water_gun,fishbowl,basketball,pins}.glb` (c8f7fd0),
  `blender/park/props.py` -> `assets/park/props/{lamp,bench,bin,coop,cart,sign,stage}.glb` (f417f28). New materials in
  Toon.PALETTE (BoothWood/Dark/Wall, Awning*, Iron, Gold, Plush*, Bowl*, Goldfish, Basketball, Shingle, BarnRed,
  Straw, Popcorn, Glass) + EMISSIVE LampGlow, BulbGlow.
  Views (canvas px, cam target m; all 0 cropped over 8 facings): booths 160 / 1.7; lamp 96 / 1.8; bench 64 / 0.5;
  bin 48 / 0.5; coop 112 / 1.2; cart 80 / 1.1; sign 64 / 1.2; stage 320 / 2.4.
  Footprints (Blender x / y, m; y- = front): booths x +-1.85, y -1.32..1.32 (awning edge included), top 4.0 m;
  bench +-0.88 / -0.31..0.29; bin r 0.33; coop +-1.27 / -1.56..0.95 (ramp sticks out 0.6 m in front: use
  -0.95..0.95 for collision so chickens can walk up it); cart -0.70..0.96 (handle) / +-0.48; sign -0.56..0.95 (arrow
  board overhangs; collide only the post, ~0.15 m); lamp r 0.26 (only the base matters); stage +-4.55 / -3.0..2.0
  (front-left steps stick out to -3.0; the deck is +-4.5 / +-2.0), top 5.6 m.
  Empties: lamp `light` (0, 3.3, 0 in Godot = globe centre); stage `stand` (0, 0.8, 0 = deck top centre, Buck's feet).
  Booth layout: counter y -1.25..-0.85 (1.05 m), aisle behind it for the carnie zombie (y -0.85..~0), game at the
  back; awning hangs off the BACK wall (a front canopy would hide the back wall from the 38 deg camera); the
  back wall shows ~1.15-2.2 m.

## Godot track log
(main session appends here)
- EnemyRig (`scripts/enemies/enemy_rig.gd`): subclass sets scene/canvas/looping/events in `_init` (ChickenRig loads
  the GLB in `_ready` from `variant`). GremlinRig keeps its API; test_ai passes.
- Chicken: HP 14, kick 5 dmg, hit radius 0.55 m, range 1.2–3.4 m, overshoot 0.5 m, flight speed = distance /
  0.45 s, cooldown 2.2–3.4 s, recover 0.45 s. Melee tokens (2) → at most 2 kick at once. Crow (alert) and the kick
  shout emit SoundStimulus 7 m → flock wakes up together. Voice = AudioStreamPlayer2D per chicken.
- WALK_SPEED 0.444, RUN_SPEED 2.083 (from chicken.py's numbers).
- Park: `tools/build_park.gd` (art / tileset / scene modes, like build_dungeon). Path = corner terrain ("Path" in the
  Terrains tab). Props in `scenes/park/props/` (lamp, bench, bin, coop, cart, sign, stage). Map 90x56 cells: plaza
  entrance (south), avenue north to Buck's stage, chicken yard + coops (NW), **east grounds left empty for the
  coaster** (~cells x 60-85, y 12-40). `main.gd` `level_path` static lets tests use the dungeon (all patched).
  `tools/test_park.gd`; `tools/floor_shots.gd -- <dir> - res://scenes/park.tscn` for overview + crops.
- Buck: `scripts/park/buck.gd` (Node2D, `lift_px` onto the deck) + `buck_rig.gd` (EnemyRig, 128 px, target 1.5 m).
- Note: test_music / test_run / test_sfx must run WITHOUT --fixed-fps (they use real-time timers / ticks).
- Coaster: `scripts/park/coaster_track.gd` (CoasterTrack: children = CoasterPiece in ride order, snapped by
  sockets in editor + game; `start_heading`, `cars`, `top_speed_mps`) + `coaster_piece.gd` (kind enum, supports per
  level, cell collision 52x32). Scenes `scenes/park/coaster/coaster.tscn` (18-piece starter circuit) and
  `coaster_piece.tscn`. Train speed = sqrt(top^2 + 2 g dh). Path = Hermite through the sockets (~arc on curves).
- Sky ride: `scripts/park/sky_line.gd` (SkyLine: SkyTower children in order, dragged freely; out/return cable
  loop with sag; buckets z_index above ground) + `sky_tower.gd`. Scenes `scenes/park/sky/`.
- `scripts/park/model_view.gd` (ModelView, @tool): static/live 3D model → outlined pixel sprite; `project()` helpers.
- Open: giant Buck (see Blender log), riding the coaster (board at the station), a path to the coaster station,
  circus tent + boss fight (2026-11-27), carnie zombies + booths.

## Round 2 (2026-11-26 late, user feedback) — done
- Giant Buck (helmet bucket, white mask, bigger Goobson, IK hands), fatter chickens, flat sky-bucket emblem (Blender A).
- Booths (4 samples on the map) + all props as 3D models (Blender B) → PropModel scenes.
- Coaster: station stop + boarding / riding / stepping off. Sky cables: continuous 2 px, depth-sorted.
- Open: the zombie carnies behind the booth counters, booth mini-games, stage steps read flat, circus tent + boss fight.

## Overnight run (2026-11-27, user: run through the night, resume after usage resets)
1. [x] Merge the portals worktree (7a66b87; your editor noise in main.tscn / dungeon_tileset.tres is in `git stash` "editor-noise ...")
2. [x] Bigger maps (park + dungeon), content kept, new space empty
3. [x] Easier map editing: textures / props / decor palette + short user guide
- Overnight run done: portals merged (worktree removed), maps 160x100 / 104x70, Map Kit dock + TileTidy + shared
  atlases + `docs/map_building.md`. All tests pass. Next: the user builds the maps; new props only after approval.

## Rooms round (2026-11-27, user decisions)
Decisions: whole-pixel zoom (normal rooms 3x, boss 2x; auto-fit integer scale) + rocker render ~15% smaller
(METRES_PER_PX 3/80 -> ~0.0441, all 3D renders); rooms always fit the screen; doors + corridors; doors lock
until the room is cleared (boss too).
Godot (main session):
- [x] METRES_PER_PX smaller + dynamic integer zoom in main.gd
- [x] Room node (own Floor/Decals/Walls + Props + Spawns + doors), room templates (dungeon S/M/L/boss, corridors,
      park blocks), camera locks to the room (fade + zoom on boss rooms), enemies inside wake on entry and don't
      respawn, doors lock until cleared (placeholder doors until a 3D door is approved), Map Kit "Rooms"
- [x] Sample room dungeon + park block map
- [x] Faster run (4.5 m/s), Shift dash (Hades: i-frames, afterimages)
- [x] Swing arc FX showing the hitbox; fireballs home on the nearest enemy (spells auto-aim by default)
Blender forks: Buck (Les Paul look, spider squat, longer limbs); rocker sprint run + dash clips.

### Blender log: Buck rework (2026-11-27)
- Guitar = his white signature Les Paul at real size x G 2.1: single cut + blunt treble horn, carved top, black binding
  band inside the white edge, black board with white edge binding, oversized open-book headstock (black face, white
  binding, 3+3 chrome tuners), 2 black humbuckers in chrome rings, tune-o-matic + stop bar, 4 black knobs (lower
  treble bout) + toggle (upper bass bout), 2 chunky red arcade kill switches with black bezels (lower bass bout, under
  the picking hand). No logo. IK palms still land on fret / strum points.
- Spider squat in both clips: limbs much longer (arm segments ~0.72 m, leg ~0.92 m human scale, torso raised UP 0.45),
  root dropped SQUAT 0.78, feet planted wide (FEET x +-0.5), knee poles out to the sides, elbow poles out/low,
  torso hunched 26-32 deg, head tilted back up. Idle = slow bob + sway; shred = deeper, rocking, tremolo.
- BuckRig: canvas_px 256, cam_target_y 3.5 (was 4.0): 0 cropped frames (idle + shred x 8 facings) at
  METRES_PER_PX 3/68.
- (Blender, rocker anims, 2026-11-27) `run` replaced by a heavy sprint sized for RUN_SPEED **4.5 m/s** (export_gltf.py
  RUN_SPEED; ankle-sweep measure 5.48 vs the old clip's 3.82 at 3.1 m/s, build/measure_run.py): 0.6 s cycle, stance 32%,
  stride (39, 23) deg, lean 20, real flight (+0.11 m), guitar pumps (pitch 9). Contacts still L 0 / R 0.5.
  New one-shot `dash` (0.267 s baked): crouch launch -> low near-horizontal lunge (spine 46, front knee driving, trailing
  leg straight back, guitar tucked to the chest) -> recover upright by the end. No events. Nothing crops (128 px canvas).
  Godot follow-ups: player.run_speed 4.5; rocker_rig.gd ANIM_EVENTS "run" second step 0.385 -> 0.30 (cycle 0.6 s);
  add `dash` as an action (blend in ~0.05, out ~0.1 to idle/run).
- Rooms round done (Buck LP guitar + spider squat, sprint, dash, swing arc, homing fireballs, rooms + doors + zoom).
  Open: 3D door model (needs approval), carnies, booth games, circus tent + Buck fight.

## Lighting + 3D world round (2026-11-27, user: "every visual asset derives from 3D")
- Forks: 3D tiles (floors/walls/hedges rendered from 3D into the same atlas layouts + normal maps);
  3D props (doors frame+bars, torch_wall, brazier, stage_light, string_pole, stage_big with spot_* Empties).
- Godot (main): [x] light kit (pixel-stepped light textures, flicker), ambient per map/room (CanvasModulate),
  PropModel lights at light*/spot* Empties, StringLights (poles + strung bulbs), dungeon torches, Buck's lit stage,
  normal-mapped tiles (CanvasTexture) once baked, 3D doors in Door.
- Blender (lights/doors track): `blender/park/lights.py` -> assets/park/props/{door_dungeon_frame, door_dungeon_bars,
  door_park_frame, door_park_bars, torch_wall, brazier, stage_light, string_pole, stage_big}.glb (+ lights.blend).
  Doors: origin = gap centre on the ground at the base line, span X (gap 2.12 m = 3 tiles); dungeon arch 3.6 m tall
  outside pillars at +-(1.06..1.48) m, portcullis 2.9 m tall (slide up 2.9 to open); park posts at +-1.22 m, arch
  sign top ~3.6 m, gate leaf 2.0 m. Empties: torch_wall `light` (0, -0.34, 2.45) Blender = Godot (0, 2.45, 0.34);
  brazier `light` (0,0,1.6); stage_light `spot` (lens, aimed forward + 35 deg down); string_pole `string` + `light`
  at 4.3 m; stage_big `spot_0..5` on the truss bar (9.6 m up, y 0.6) aimed at the deck, `stand` (0,0,1.0).
  Every spot Empty's Godot -Z = beam direction. New toon names: DoorStone, DoorStoneDark (PALETTE); Flame, FlameCore,
  SpotLens (EMISSIVE). Views (canvas, cam y): doors 128/1.0-1.8, torch 64/1.4, brazier 64/0.8, stage_light 64/0.7,
  string_pole 128/2.4, stage_big 480/4.2 (PropModel sizes canvases itself). 0 crops. PropModel scenes:
  scenes/park/props/{torch_wall (footprint 0: wall-mounted), brazier, stage_light, string_pole, stage_big}.tscn.
- 3D tiles (fork, 2026-11-27): tile atlases are now rendered from 3D. `blender/tiles/build_tiles.py` -> `assets/tiles_src/*.glb`
  (periodic blocks: cobbles base/worn/damaged, grass/dirt per-tile bases + per-variant tufts/pebbles, plaza boards,
  dungeon wall + cap, park hedge, iron fence across / running away). `tools/bake_tiles.gd` (window) renders them with
  the game camera (3x3 periodic copies, middle kept = seamless) + its own toon palette (TILE_PALETTE, toon.gd
  untouched) into the SAME atlas layouts + normal maps `*_tiles_n.png` (R right, G screen-UP, B out; ground-aligned:
  flat ground (0,0,1), wall face (0,-1,0); verified with a PointLight2D). Pillar / curb cells keep their old pixels.
  `tools/wire_tile_normals.gd`: `*_tiles_lit.tres` CanvasTextures in both TileSets (TileTidy.source_kit reads
  through CanvasTexture). Re-bake: blender -b -P blender/tiles/build_tiles.py && godot --headless --path . --import
  && godot --path . -s tools/bake_tiles.gd && godot --headless --path . --import && godot --headless --path . -s
  tools/wire_tile_normals.gd. Old procedural art: tools/build_dungeon.gd / build_park.gd `art`.
- Lighting + 3D world round done (drafts for approval): 3D tiles + normal maps, 3D doors, torches/braziers, lit stage + strings.
- 3D decals (Blender, decal fork): every decal cell of assets/env/dungeon_decals.png + park_decals.png is rendered
  from a small 3D model (blender/tiles/build_tiles.py `decal_*`, layouts DECALS_DUNGEON / DECALS_PARK, mirrored in
  tools/bake_tiles.gd) with normal maps (*_decals_n.png) wired as CanvasTextures (*_decals_lit.tres) into both
  TileSets (sources 1 + 3). Raised objects get a 1 px outline; stains/cracks/water stay flat with a wet sheen.
  Contact-shadow cells keep their pixels. Also from 3D now: dungeon pillar cells (cols 4-7 rows 8-12) and park
  curbs (row 4 cols 4-7). Re-bake: blender -b -P blender/tiles/build_tiles.py && godot --headless --path . --import
  && godot --path . -s tools/bake_tiles.gd [-- tiles|decals] && godot --headless --path . -s tools/wire_tile_normals.gd
  (decor scenes in scenes/decor/ + pillar props use the PNG regions directly: they pick up the new art, unlit-normal).
- 3D props round 3 (24bc99a): pillar / pillar_broken / dummy / decor (bone piles, skull, chain, blood_pool, puddle,
  moss_patch) / portal ring now 3D (blender/dungeon/dungeon_props.py -> assets/dungeon/props, same scene paths).
  Dummy = PropModel child "Model" (dummy.gd flashes via the outline shader, orange modulate for burn). Portal adds a
  PropModel ring (RING_* in metres mirrored from dungeon_props.py) and draws only the vortex. Drafts awaiting approval
  (Map Kit only): scenes/dungeon/props/{crate,crate_stack,barrel,cobweb,bookshelf_broken,chains_hanging},
  scenes/park/props/{balloon_cart,ticket_booth,cotton_candy_stand} (blender/park/dressing.py). Galleries:
  build/shots/gallery_{dungeon,decor,park}.png.

## Session end 2026-11-27 — where to pick up
Done (all committed): rooms + doors + zoom, sprint + dash, swing arc, auto-aim, giant spider Buck (Les Paul),
lighting (torches, lamps, stage spots, string lights, cool ambient vs warm light, character self-lights),
3D tiles + decals + doors + props (pillars, dummy, decor, portal ring), texture pass (docs/art/texture_principles.md).
Waiting on the user:
- Approve / change the DRAFT dressing (Map Kit only, not in maps): dungeon crate, crate_stack, barrel, cobweb,
  bookshelf_broken, chains_hanging; carnival balloon_cart, ticket_booth, cotton_candy_stand
  (review: `godot --path . -s tools/gallery.gd -- build/shots/gallery.png <Dungeon|Park>`).
- Feedback on darkness level / colours / door look.
Open next: zombie carnies behind the booths, booth mini-games, circus tent + Buck boss fight, 3D vortex/FX.
Known: test_run's double-tap check is wall-clock based and can flake when the machine is busy (re-run passes).
