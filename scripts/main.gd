extends Control
## Game shell: the 2D world renders into a low-res SubViewport that the container upscales
## (nearest, integer) to the window; the HUD stays at full resolution on top.
## Stretch is off, so a bigger window shows more of the world at the same pixel size. One game pixel is
## `pixel_scale` window pixels (whole numbers only: never mixels); rooms set it so they fit the window
## (zoom_to_fit: normal rooms ~3x, boss rooms ~2x), open maps use DEFAULT_SCALE.

const DEFAULT_SCALE := 3
const MAX_SCALE := 4
const WINDOW_PX := Vector2i(1920, 1280)    # window size when it opens (capped to the screen)

const BINDINGS := {
	"move_up": [KEY_UP], "move_down": [KEY_DOWN], "move_left": [KEY_LEFT], "move_right": [KEY_RIGHT],
	"swing": [KEY_J, MOUSE_BUTTON_LEFT], "strum": [KEY_K], "move_mouse": [MOUSE_BUTTON_RIGHT],
	"cycle_guitar": [KEY_1], "cycle_armor": [KEY_2], "cycle_boots": [KEY_3], "toggle_music": [KEY_M],
	"seq_record": [KEY_Z], "seq_play": [KEY_X], "seq_clear": [KEY_C], "cycle_instrument": [KEY_V],
	"octave_down": [KEY_BRACKETLEFT], "octave_up": [KEY_BRACKETRIGHT], "tap_tempo": [KEY_T], "seq_rest": [KEY_SPACE],
	"dash": [KEY_SHIFT], "lock_on": [KEY_L], "lock_switch": [KEY_SEMICOLON],
	"pedal_menu": [KEY_TAB], "pedal_bypass": [KEY_B, KEY_SPACE],      # PedalboardMenu (bypass only in the menu)
	# note keys, low to high (Spellbook: E minor pentatonic)
	"note_0": [KEY_Q], "note_1": [KEY_W], "note_2": [KEY_E], "note_3": [KEY_R],
	"note_4": [KEY_A], "note_5": [KEY_S], "note_6": [KEY_D], "note_7": [KEY_F],
}
const MOUSE_ACTIONS := ["swing", "move_mouse"]
## Gamepad: left stick moves (axis, direction), face buttons act.
const JOY_AXES := {"move_left": [JOY_AXIS_LEFT_X, -1.0], "move_right": [JOY_AXIS_LEFT_X, 1.0],
		"move_up": [JOY_AXIS_LEFT_Y, -1.0], "move_down": [JOY_AXIS_LEFT_Y, 1.0]}
const JOY_BUTTONS := {"swing": JOY_BUTTON_X, "strum": JOY_BUTTON_Y, "dash": JOY_BUTTON_A,
		"lock_on": JOY_BUTTON_RIGHT_SHOULDER, "lock_switch": JOY_BUTTON_LEFT_SHOULDER, "pedal_menu": JOY_BUTTON_BACK}

## The map the game starts on. Maps are separate scenes loaded by path (main.tscn doesn't instance one),
## and only one is ever in memory: travel() frees the current map before loading the next.
const START_LEVEL := "res://scenes/maps/park_rooms.tscn"
const FADE_S := 0.25

## Tests / tools: start on this map instead of START_LEVEL (e.g. the dungeon, whose layout they rely on).
static var level_path := ""

## Emitted after travel() freed the old map (before the next one loads) and after the new one is in.
signal level_unloaded(path: String)
signal level_loaded(path: String)

@onready var viewport: SubViewport = $Game/GameViewport
@onready var player: CharacterBody2D = $Game/GameViewport/World/Player
@onready var hud: Label = $HUD
var music: Music
var sequencer: Sequencer
var pedal_menu: PedalboardMenu
var travelling := false
## Window pixels per game pixel (whole number). Change it with set_pixel_scale() / zoom_to_fit().
var pixel_scale := DEFAULT_SCALE
var _fade: ColorRect


## The first map loads synchronously, so World/Player exist by the time anything asks for them.
func _enter_tree() -> void:
	var level: Node = load(level_path if not level_path.is_empty() else START_LEVEL).instantiate()
	level.name = "World"
	$Game/GameViewport.add_child(level)


func _ready() -> void:
	_setup_input()
	music = Music.new()
	music.name = "Music"
	add_child(music)
	# step sequencer: its own Sfx (slightly under live notes), clocked by the backing track
	var loop_sfx := Sfx.new()
	loop_sfx.name = "LoopSfx"
	loop_sfx.note_volume_db = -8.0
	add_child(loop_sfx)
	sequencer = Sequencer.new()
	sequencer.name = "Sequencer"
	sequencer.music = music
	sequencer.sfx = loop_sfx
	add_child(sequencer)
	player.note_played.connect(sequencer.record)
	sequencer.bpm_changed.connect(music.set_bpm)
	var view := SequencerView.new()
	view.sequencer = sequencer
	add_child(view)
	view.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	view.position = Vector2(12, size.y - view.custom_minimum_size.y - 10)
	view.anchor_top = 1.0
	view.anchor_bottom = 1.0
	view.offset_top = -view.custom_minimum_size.y - 10
	view.offset_bottom = -10
	# the pedalboard screen (Tab); pickups are per map (_populate_level)
	pedal_menu = PedalboardMenu.new()
	pedal_menu.name = "PedalboardMenu"
	pedal_menu.pedalboard = player.pedalboard
	pedal_menu.pixel_scale = pixel_scale
	add_child(pedal_menu)
	_fade = ColorRect.new()
	_fade.name = "Fade"
	_fade.color = Color(0, 0, 0, 0)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fade)
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_populate_level()
	_fit_window()
	set_pixel_scale(DEFAULT_SCALE)
	player.get_node("Camera2D").scrolled.connect(_on_camera_scrolled)
	_on_camera_scrolled(Vector2.ZERO)


## Whole-pixel zoom: 1 game px = `s` window px (the game view gets bigger as s gets smaller).
func set_pixel_scale(s: int) -> void:
	pixel_scale = clampi(s, 1, MAX_SCALE)
	$Game.stretch_shrink = pixel_scale
	if pedal_menu:
		pedal_menu.pixel_scale = pixel_scale
	_on_camera_scrolled(Vector2.ZERO)


## The largest whole-pixel scale at which a `size_px` (game px) area fits the window, capped at `cap`.
func scale_to_fit(size_px: Vector2, cap := DEFAULT_SCALE) -> int:
	var win := Vector2(get_viewport_rect().size) - Vector2.ONE * 2.0 * PixelCamera.MARGIN_PX
	var s := floori(minf(win.x / maxf(size_px.x, 1.0), win.y / maxf(size_px.y, 1.0)))
	return clampi(s, 1, cap)


## Per-map runtime content: enemies at the spawn markers, pedal pickups not collected yet, portal hooks.
func _populate_level() -> void:
	var world := viewport.get_node(^"World")
	var enemies := EnemySpawner.new()        # enemies at the level's enemy_spawn markers
	enemies.name = "Enemies"
	world.add_child(enemies)
	PedalPickup.spawn_all(world, player)
	for p: Portal in world.find_children("*", "Portal", true, false):
		p.entered.connect(_on_portal_entered)
	if world.has_signal(&"room_entered"):
		world.room_entered.connect(_on_room_entered)


const ROOM_GLIDE_S := 0.35
const BOSS_MAX_SCALE := 2
var _framed_once := false


## Frame the room: the camera's limits = the room (it always fits: the zoom is the largest whole-pixel scale
## at which it does; boss rooms zoom out to at most 2x). A zoom change fades through black; same zoom glides.
func _on_room_entered(room: Room) -> void:
	var cam: PixelCamera = player.get_node(^"Camera2D")
	var r := room.rect()
	var s := scale_to_fit(r.size, BOSS_MAX_SCALE if room.boss else DEFAULT_SCALE)
	var rezoom := s != pixel_scale
	if rezoom and _framed_once and not travelling:
		await _fade_to(0.8, 0.12)
	cam.limit_left = int(r.position.x)
	cam.limit_top = int(r.position.y)
	cam.limit_right = int(r.end.x)
	cam.limit_bottom = int(r.end.y)
	if rezoom:
		set_pixel_scale(s)
	elif _framed_once:
		cam.glide(ROOM_GLIDE_S)
	if rezoom and _framed_once and not travelling:
		await _fade_to(0.0, 0.12)
	_framed_once = true


func _on_portal_entered(portal: Portal) -> void:
	travel(portal.target_level, portal.target_portal)


## Moves the player (same node: gear, pedals, spells, sequencer all carry over) to another map, arriving at
## its portal `arrive_at` (or its Player start). Fade out -> free the old map -> load the new one on a
## worker thread -> swap the player into the new map's Player slot -> fade in. The two maps are never in
## memory together.
func travel(path: String, arrive_at: StringName = &"") -> void:
	if travelling or path.is_empty():
		return
	if not ResourceLoader.exists(path):
		push_error("Portal target %s doesn't exist" % path)
		return
	travelling = true
	pedal_menu.set_process_unhandled_input(false)
	var world := viewport.get_node(^"World")
	world.process_mode = Node.PROCESS_MODE_DISABLED      # freeze the room (and the player) while fading
	await _fade_to(1.0)
	# unload: keep the player + its pedal trail, free everything else of the old map
	var old_path := world.scene_file_path
	for n: Node in [player, player.trail]:
		if n:
			n.get_parent().remove_child(n)
	viewport.remove_child(world)
	world.free()
	level_unloaded.emit(old_path)
	# load the next map off the main thread
	var err := ResourceLoader.load_threaded_request(path, "PackedScene")
	while err == OK and ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		await get_tree().process_frame
	var scene := ResourceLoader.load_threaded_get(path) as PackedScene if err == OK else null
	if scene == null:                                    # shouldn't happen (exists() passed): go back
		push_error("Couldn't load %s" % path)
		scene = load(old_path)
		arrive_at = &""
	var level := scene.instantiate()
	scene = null
	level.name = "World"
	# the map's own Player is just its start point: put ours in its place (same index, for draw order)
	var start := level.get_node_or_null(^"Player") as Node2D
	var at := Vector2.ZERO
	var index := level.get_child_count()
	if start:
		at = start.position
		index = start.get_index()
		level.remove_child(start)
		start.free()
	level.add_child(player)
	level.move_child(player, index)
	if player.trail:
		level.add_child(player.trail)
	for p: Portal in level.find_children("*", "Portal", true, false):
		if p.portal_id == arrive_at and not arrive_at.is_empty():
			at = p.arrive_point()
	player.arrive(at)
	viewport.add_child(level)            # LevelRoot._ready bakes navigation and fits the camera
	_framed_once = false                 # the first room of the new map is framed without a glide
	if level.find_children("*", "Room", true, false).is_empty():
		set_pixel_scale(DEFAULT_SCALE)
	_populate_level()
	level_loaded.emit(level.scene_file_path)
	await get_tree().process_frame       # one frame for the camera to settle on the new room
	await _fade_to(0.0)
	pedal_menu.set_process_unhandled_input(true)
	travelling = false


func _fade_to(alpha: float, seconds := FADE_S) -> void:
	var tw := create_tween()
	tw.tween_property(_fade, ^"color:a", alpha, seconds)
	await tw.finished


func _fit_window() -> void:
	var screen := DisplayServer.screen_get_usable_rect(DisplayServer.window_get_current_screen())
	var size := WINDOW_PX.min(screen.size - Vector2i(0, 60))      # leave room for the title bar
	if DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_WINDOWED and size != DisplayServer.window_get_size():
		DisplayServer.window_set_size(size)
		DisplayServer.window_set_position(screen.position + (screen.size - size) / 2)


## Smooth scrolling: the game view is PixelCamera.MARGIN_PX game px bigger than the window on every
## side and shifted by the camera's sub-pixel remainder, in whole window pixels.
func _on_camera_scrolled(subpixel: Vector2) -> void:
	var margin := float(PixelCamera.MARGIN_PX * pixel_scale)
	var shift := (-subpixel * pixel_scale).round()
	var game: Control = $Game
	game.offset_left = -margin + shift.x
	game.offset_right = margin + shift.x
	game.offset_top = -margin + shift.y
	game.offset_bottom = margin + shift.y


func _process(_delta: float) -> void:
	hud.text = ("Arrows / hold RMB move   Shift dash   J/LMB swing   K strum   L lock-on%s   ; switch   1-3 gear   M music (%s)\n" % [" (ON)" if player.lock_on.enabled else "", music.current_chord() if not music.muted else "off"]
			+ "Notes  Q W E R A S D F  =  E G A B D E G A\n"
			+ "Fire: triad (Q W R, W R A ...)   Lightning: skip 1 3 2 4 3 5... (Q E W R E A ...), pause to release\n"
			+ player.spellbook.describe() + "    Instrument (V): " + Sfx.INSTRUMENTS[player.instrument][0] + "    Octave ([ ]): %+d\n" % player.octave
			+ player.gear_summary() + "\nPedals (Tab): " + player.pedalboard.summary())


func _setup_input() -> void:
	for action: String in BINDINGS:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		for code: int in BINDINGS[action]:
			var ev: InputEvent
			if action in MOUSE_ACTIONS and code <= MOUSE_BUTTON_XBUTTON2:
				ev = InputEventMouseButton.new()
				ev.button_index = code
			else:
				ev = InputEventKey.new()
				ev.physical_keycode = code
			InputMap.action_add_event(action, ev)
		if action in JOY_AXES:
			var m := InputEventJoypadMotion.new()
			m.axis = JOY_AXES[action][0]
			m.axis_value = JOY_AXES[action][1]
			InputMap.action_add_event(action, m)
			InputMap.action_set_deadzone(action, 0.2)
		if action in JOY_BUTTONS:
			var b := InputEventJoypadButton.new()
			b.button_index = JOY_BUTTONS[action]
			InputMap.action_add_event(action, b)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_music"):
		music.toggle(sequencer.phase())
	elif event.is_action_pressed("tap_tempo"):
		sequencer.tap()
	elif event.is_action_pressed("seq_rest"):
		sequencer.add_rest()
	elif event.is_action_pressed("seq_record"):
		sequencer.toggle_record()
	elif event.is_action_pressed("seq_play"):
		sequencer.toggle_play()
	elif event.is_action_pressed("seq_clear"):
		sequencer.clear()
