class_name StageSelect
extends Control
## Pick a stage (docs/specs/menus.md#stage-select): a big preview of the highlighted stage and a row
## of thumbnails. Back returns to the character select.

const THUMBNAIL := Vector2(64, 36)
## Where the title's top goes in the brush font (its letters then end just above the preview).
const TITLE_TOP := 2.0
## Ticks between the end of the stage's announcement and the match starting.
const START_GAP := 10

var _tiles: Array[SelectTile] = []
## Off until the screen has opened, so the first highlight makes no sound.
var _sounds_on := false
## Ticks left until the match starts; 0 = no stage chosen yet.
var _start_in := 0

@onready var _row := $Thumbnails as HBoxContainer
@onready var _preview := $Preview/Picture as TextureRect
@onready var _name := $Name as Label


func _ready() -> void:
	Game.in_menu = true
	Game.play_menu_music()
	InkFont.apply_title($Title as Label, TITLE_TOP)
	var start := 0
	for i in StageData.ALL_IDS.size():
		var stage := StageData.load_stage(StageData.ALL_IDS[i])
		var tile := SelectTile.new()
		tile.stage_id = stage.id
		tile.setup(THUMBNAIL, stage.background)
		if stage.id == Game.stage_id:
			start = i
		tile.focus_entered.connect(_on_tile_focused.bind(i))
		tile.pressed.connect(choose.bind(i))
		_row.add_child(tile)
		_tiles.append(tile)
	SelectTile.wrap_rows(_tiles, _tiles.size())
	_tiles[start].grab_focus()
	_sounds_on = true


## The next screen sets it again (the match leaves it off, so the mute choices apply there).
func _exit_tree() -> void:
	Game.in_menu = false


## While the chosen stage is announced, every key is swallowed before the tiles see it.
func _input(event: InputEvent) -> void:
	if is_starting() and not event is InputEventMouse:
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		back()


func get_tiles() -> Array[SelectTile]:
	return _tiles


func get_preview_texture() -> Texture2D:
	return _preview.texture


func get_name_text() -> String:
	return _name.text


## True once a stage is chosen, while its name is said.
func is_starting() -> bool:
	return _start_in > 0


## Ticks to wait after choosing before the match starts: the stage's announcement, then START_GAP.
static func start_delay(stage_id: String) -> int:
	var voice := Game.stage_announcer_stream(stage_id)
	var length := ceili(voice.get_length() * Engine.physics_ticks_per_second) if voice else 0
	return length + START_GAP


## Chooses stage number `index` (in StageData.ALL_IDS order): the announcer says its name, and the
## match starts once it's said (advance()). Ignored once a stage is chosen.
func choose(index: int) -> void:
	if is_starting():
		return
	Game.play_sfx("menu_confirm")
	Game.stage_id = StageData.ALL_IDS[index]
	_sounds_on = false
	_tiles[index].grab_focus()
	Game.play_stage_announcer(Game.stage_id)
	_start_in = start_delay(Game.stage_id)


func back() -> void:
	if is_starting():
		return
	Game.play_sfx("menu_back")
	Game.go_to(Game.CHARACTER_SELECT_PATH)


func _on_tile_focused(index: int) -> void:
	if _sounds_on:
		Game.play_sfx("menu_move")
	var stage := StageData.load_stage(StageData.ALL_IDS[index])
	_preview.texture = stage.background
	_name.text = stage.display_name


## The screen's own tick (60 a second): counts down to the match once a stage is chosen.
func _physics_process(_delta: float) -> void:
	advance(1)


## `ticks` ticks on.
func advance(ticks: int) -> void:
	for i in ticks:
		if _start_in > 0:
			_start_in -= 1
			if _start_in == 0:
				Game.go_to(Game.MATCH_PATH)
