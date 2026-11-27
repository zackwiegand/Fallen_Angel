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
- [ ] chicken + rooster model, clips, GLBs (`blender/enemies/chicken.py`)
- [ ] visual check tool (`tools/chicken_shots.gd`)
- [ ] Buck model + idle (`blender/enemies/buck.py`)
- [ ] roller coaster pieces (`blender/park/coaster.py`)
- [ ] sky bucket (chicken bucket) + cable tower (`blender/park/sky_bucket.py`)

Godot track (main session):
- [ ] `EnemyRig` base (generalise `GremlinRig`), gremlin unchanged
- [ ] chicken body + brain + kick + sounds (`scripts/enemies/chicken*.gd`), scenes hen / rooster
- [ ] tests `tools/test_chicken.gd`
- [ ] Buck NPC scene placed in the map
- [ ] park map `scenes/park.tscn` (tileset: grass, dirt paths, plaza, fences) + main loads it
- [ ] coaster pieces as editor scenes + cart ride; sky bucket line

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

## Godot track log
(main session appends here)
