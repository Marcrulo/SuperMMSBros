extends Node
## The Game autoload (docs/specs/menus.md): always loaded, so it outlives scene changes. Keeps
## what was chosen in the menus, changes between the screens, and lets the game keys drive menus.

const CHARACTER_SELECT_PATH := "res://ui/character_select.tscn"
const STAGE_SELECT_PATH := "res://ui/stage_select.tscn"
const MATCH_PATH := "res://match/match.tscn"
const RESULTS_PATH := "res://ui/results.tscn"
const ROSTER_PATH := "res://fighter/roster.tres"
const DEFAULT_CHARACTER := CharacterData.DEFAULT_ID
## P2's character when the menus were skipped.
const DEFAULT_P2_CHARACTER := "slot_02"
## Seconds the audio engine gets to release the music before quitting.
const QUIT_DELAY := 0.1
## Menu sound effects (docs/specs/menus.md#sound): assets/sfx/<name>.wav.
const SFX_DIR := "res://assets/sfx/"
const SOUNDS: Array[String] = ["menu_move", "menu_confirm", "menu_back", "menu_locked"]
const MENU_TRACK := "menu"
## The announcer saying each character's name: assets/sfx/announcer/<character id>.wav.
const ANNOUNCER_DIR := "res://assets/sfx/announcer/"
## ...and each stage's name: assets/sfx/announcer/stages/<stage id>.wav.
const STAGE_ANNOUNCER_DIR := "res://assets/sfx/announcer/stages/"
## The gameplay actions each player gets a copy of: p1_<action> (keyboard keys only) and
## p2_<action> (gamepad only) (docs/specs/controls-and-display.md#two-players).
const PLAYER_ACTIONS: Array[String] = ["move_left", "move_right", "up", "down", "jump", "attack",
		"special", "shield"]
## Where the mute choices are saved (docs/specs/match-and-stage.md#pause).
const SETTINGS_PATH := "user://settings.cfg"
## Menu action ← the game actions whose keys and buttons it also accepts.
const MENU_KEYS := {
	"ui_left": ["move_left"], "ui_right": ["move_right"], "ui_up": ["up"], "ui_down": ["down"],
	"ui_accept": ["attack", "jump"], "ui_cancel": ["shield"],
}

## P1's character, by id.
var character_id: String = DEFAULT_CHARACTER
## P2's character, by id: chosen after P1's on the character select (docs/specs/menus.md).
var p2_character_id: String = DEFAULT_P2_CHARACTER
## Who plays each side: "human" or "cpu" (docs/specs/menus.md#players-and-cpus).
var player_kinds: Array[String] = ["human", "cpu"]
## Each player's difficulty when it's a CPU (CpuDifficulty.EASY / MEDIUM / HARD).
var cpu_difficulties: Array[int] = [CpuDifficulty.MEDIUM, CpuDifficulty.MEDIUM]
## True once both players' choices were confirmed (Ready): the character select then opens with
## them shown, on Ready.
var picks_made: bool = false
## The chosen stage's id; empty until one is chosen (the Match then uses the default).
var stage_id: String = ""
## How the last match ended (docs/specs/match-and-stage.md#game); null before the first one.
var last_result: MatchResult = null
## Tests turn this off: go_to() then only records where it would go.
var change_scenes: bool = true
## True once the game itself started a match (go_to the match): the Match then takes its
## controllers from `--p1`/`--p2` (the trained CPU by default). Matches built by tests leave it off.
var options_match: bool = false
## The last scene go_to() was asked for.
var requested_scene: String = ""
## The last sound effect played (for tests).
var last_sfx: String = ""
## The last character or stage the announcer was asked to name (for tests).
var last_announcer: String = ""
## Where save_settings()/load_settings() keep the mute choices (tests use their own file).
var settings_path: String = SETTINGS_PATH
## True while a select screen is open: the mute choices don't apply there (they are for the match).
var in_menu: bool = false:
	set(value):
		in_menu = value
		_apply_mutes()
## All music (the Music bus) or all sound effects (the SFX bus) muted, in the match.
var music_muted: bool = false:
	set(value):
		music_muted = value
		_apply_mutes()
var sfx_muted: bool = false:
	set(value):
		sfx_muted = value
		_apply_mutes()

## Here, not in a screen, so the menu music carries on across screens and a sound effect finishes
## after its screen is gone.
var _menu_music := AudioStreamPlayer.new()
var _sfx: Dictionary[String, AudioStreamPlayer] = {}
var _announcer := AudioStreamPlayer.new()


## Here, not in _ready(): the first screen's labels enter the tree before this autoload is ready.
func _enter_tree() -> void:
	# Every label, in every scene, gets the ink font as it enters the tree.
	get_tree().node_added.connect(_on_node_added)
	for label in get_tree().root.find_children("*", "Label", true, false):
		InkFont.apply_to(label as Label)


func _ready() -> void:
	# Closing the window goes through quit() instead of stopping the engine at once.
	get_tree().auto_accept_quit = false
	_menu_music.bus = &"Music"
	add_child(_menu_music)
	for sound in SOUNDS:
		var player := AudioStreamPlayer.new()
		# Not every sound is in git; a missing one stays silent.
		var path := SFX_DIR + sound + ".wav"
		if ResourceLoader.exists(path):
			player.stream = load(path)
		player.bus = &"SFX"
		# The pause menu plays them while the game is paused.
		player.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(player)
		_sfx[sound] = player
	_announcer.bus = &"SFX"
	add_child(_announcer)
	apply_character_option(OS.get_cmdline_user_args())
	apply_cpu_options(OS.get_cmdline_user_args())
	load_settings()
	make_player_actions()
	for menu_action: String in MENU_KEYS:
		for game_action: String in MENU_KEYS[menu_action]:
			for event in InputMap.action_get_events(game_action):
				InputMap.action_add_event(menu_action, event)


func _on_node_added(node: Node) -> void:
	if node is Label:
		InkFont.apply_to(node as Label)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		quit()


## Quits cleanly: frees the current scene first and gives the audio engine a moment (real time, it
## runs on its own thread) to let go of the music, then stops the game. Quitting mid-track otherwise
## leaves the track "in use" at exit. Shutdown only, so not counted in ticks.
func quit() -> void:
	var tree := get_tree()
	stop_menu_music()
	for player: AudioStreamPlayer in _sfx.values():
		player.stop()
	_announcer.stop()
	if tree.current_scene != null:
		tree.current_scene.queue_free()
	await tree.create_timer(QUIT_DELAY).timeout
	tree.quit()


## True when the command line already says which stage to play: then the menus are skipped.
static func should_skip_menus(args: PackedStringArray) -> bool:
	for arg in args:
		if arg.begins_with("--stage="):
			return true
	return false


## `--char=<name>` (docs/specs/architecture.md#command-line-options): P1 plays that character;
## `--p2char=<name>`: P2 does, when the menus are skipped.
func apply_character_option(args: PackedStringArray) -> void:
	var id := character_from_args(args)
	if id != "":
		character_id = id
	var p2_id := character_from_args(args, "--p2char=")
	if p2_id != "":
		p2_character_id = p2_id


## Makes p1_<action> with each PLAYER_ACTIONS action's keyboard keys and p2_<action> with its
## gamepad buttons and stick directions, with the same dead zone (once).
static func make_player_actions() -> void:
	for action in PLAYER_ACTIONS:
		for prefix in ["p1_", "p2_"]:
			var copy: String = prefix + action
			if InputMap.has_action(copy):
				continue
			InputMap.add_action(copy, InputMap.action_get_deadzone(action))
			for event in InputMap.action_get_events(action):
				var is_key := event is InputEventKey
				if is_key == (prefix == "p1_"):
					InputMap.action_add_event(copy, event)


## `--difficulty=easy|medium|hard` sets both CPUs' difficulty; skipping the menus without it plays
## them at Hard (docs/specs/trained-cpu.md#difficulty).
func apply_cpu_options(args: PackedStringArray) -> void:
	var level := CpuDifficulty.HARD if should_skip_menus(args) else -1
	for arg in args:
		if arg.begins_with("--difficulty="):
			var named := CpuDifficulty.level_named(arg.trim_prefix("--difficulty="))
			if named < 0:
				push_warning("%s: no such difficulty (easy, medium or hard)" % arg)
			else:
				level = named
	if level >= 0:
		cpu_difficulties = [level, level] as Array[int]


## Player `player`'s tag (docs/specs/menus.md#players-and-cpus): "CPU" for a CPU, else "P1"/"P2".
func player_tag(player: int) -> String:
	return "CPU" if player_kinds[player] == "cpu" else "P%d" % (player + 1)


func is_cpu(player: int) -> bool:
	return player_kinds[player] == "cpu"


## Player `player`'s CPU difficulty.
func difficulty(player: int) -> CpuDifficulty:
	return CpuDifficulty.of(cpu_difficulties[player])


## The id of the playable character `--char=` (or `prefix`) names (its first name in any case, or
## its id), or "" for none or an unknown name.
func character_from_args(args: PackedStringArray, prefix: String = "--char=") -> String:
	for arg in args:
		if not arg.begins_with(prefix):
			continue
		var wanted := arg.trim_prefix(prefix).to_lower()
		for candidate in roster().characters:
			var first_name := candidate.display_name.get_slice(" ", 0).to_lower()
			if candidate.playable and (wanted == first_name or wanted == candidate.id):
				return candidate.id
		push_warning("%s%s: no playable character by that name" % [prefix, wanted])
	return ""


## Saves the mute choices.
func save_settings() -> void:
	var config := ConfigFile.new()
	config.set_value("audio", "music_muted", music_muted)
	config.set_value("audio", "sfx_muted", sfx_muted)
	config.save(settings_path)


## Loads the mute choices (both off when nothing was saved yet).
func load_settings() -> void:
	var config := ConfigFile.new()
	config.load(settings_path)
	music_muted = config.get_value("audio", "music_muted", false)
	sfx_muted = config.get_value("audio", "sfx_muted", false)


## The buses follow the mute choices, except on the select screens, where nothing is ever muted.
func _apply_mutes() -> void:
	_mute_bus(&"Music", music_muted and not in_menu)
	_mute_bus(&"SFX", sfx_muted and not in_menu)


func _mute_bus(bus: StringName, muted: bool) -> void:
	var index := AudioServer.get_bus_index(bus)
	if index >= 0:
		AudioServer.set_bus_mute(index, muted)


func roster() -> Roster:
	return load(ROSTER_PATH) as Roster


## P1's character (the default one if the id is unknown or not playable).
func character() -> CharacterData:
	return _playable_or_default(character_id)


## P2's character (the default one if the id is unknown or not playable).
func p2_character() -> CharacterData:
	return _playable_or_default(p2_character_id)


func _playable_or_default(id: String) -> CharacterData:
	var chosen := roster().find(id)
	return chosen if chosen != null and chosen.playable else roster().find(DEFAULT_CHARACTER)


## Plays a menu sound effect (one of SOUNDS), from the start.
func play_sfx(sound: String) -> void:
	last_sfx = sound
	if _sfx[sound].stream != null:
		_sfx[sound].play()


static func announcer_path(character_id: String) -> String:
	return ANNOUNCER_DIR + character_id + ".wav"


## The announcer's recording of a character's name (null when it has none).
static func announcer_stream(character_id: String) -> AudioStream:
	var path := announcer_path(character_id)
	return load(path) as AudioStream if ResourceLoader.exists(path) else null


## The announcer says a character's name, stopping any name still being said.
func play_announcer(character_id: String) -> void:
	last_announcer = character_id
	_say(announcer_stream(character_id))


static func stage_announcer_path(stage_id: String) -> String:
	return STAGE_ANNOUNCER_DIR + stage_id + ".wav"


## The announcer's recording of a stage's name (null when it has none).
static func stage_announcer_stream(stage_id: String) -> AudioStream:
	var path := stage_announcer_path(stage_id)
	return load(path) as AudioStream if ResourceLoader.exists(path) else null


## The announcer says a stage's name, stopping any name still being said.
func play_stage_announcer(stage_id: String) -> void:
	last_announcer = stage_id
	_say(stage_announcer_stream(stage_id))


func _say(voice: AudioStream) -> void:
	_announcer.stop()
	_announcer.stream = voice
	if voice != null:
		_announcer.play()


func stop_announcer() -> void:
	_announcer.stop()


func sfx_player(sound: String) -> AudioStreamPlayer:
	return _sfx[sound]


## Starts the looping menu music, unless it's already playing (it carries on between screens).
func play_menu_music() -> void:
	if _menu_music.playing:
		return
	_menu_music.stream = MusicLibrary.load_looping(MENU_TRACK)
	if _menu_music.stream != null:
		_menu_music.play()


func stop_menu_music() -> void:
	_menu_music.stop()


func menu_music_player() -> AudioStreamPlayer:
	return _menu_music


## Switches to the scene at `path` (after this frame, so the current one finishes cleanly). The
## menu music stops when the match starts.
func go_to(path: String) -> void:
	requested_scene = path
	if path == MATCH_PATH:
		stop_menu_music()
	if change_scenes:
		if path == MATCH_PATH:
			options_match = true
		get_tree().change_scene_to_file.call_deferred(path)
