class_name StageSelect
extends Control
## Pick a stage (docs/specs/menus.md#stage-select): a big slanted preview of the highlighted stage
## with its name over it, the two chosen fighters on either side, and a row of slanted thumbnail
## cards. Back returns to the character select.

const THUMBNAIL := Vector2(64, 36)
## From one card's left edge to the next one's, and the row's top.
const STEP_X := 70.0
const ROW_TOP := 206.0
const PREVIEW_RECT := Rect2(92, 40, 296, 150)
## The stage's name over the preview's top edge: its middle, tilt, size, and the widest it gets.
const NAME_CENTER := Vector2(244, 42)
const NAME_TILT := -0.05
const NAME_SIZE := 26
const NAME_WIDTH := 300.0
const MIN_NAME_SIZE := 12
## The fighters' cut-out portraits on either side: scale, P1's top-left corner (P2 mirrored).
const FIGHTER_SCALE := 0.45
const FIGHTER_AT := Vector2(-8, 76)
## "GET READY" right across the preview once a stage is chosen, sliding in from the right.
const BANNER_RECT := Rect2(-12, 104, 504, 28)
const BANNER_TEXT := "GET READY"
const BANNER_SLIDE_TICKS := 8
## Where the title's top goes in the brush font (its letters then end just above the preview).
const TITLE_TOP := 0.0
## Ticks between the end of the stage's announcement and the match starting.
const START_GAP := 10

var _tiles: Array[SelectTile] = []
## Off until the screen has opened, so the first highlight makes no sound.
var _sounds_on := false
## Ticks left until the match starts; 0 = no stage chosen yet.
var _start_in := 0
var _preview := StagePreview.new()
var _name := BrushText.new()
var _name_text := ""
var _banner := Panel.new()
var _banner_slide := 0

@onready var _row := $Thumbnails as Control


func _ready() -> void:
	Game.in_menu = true
	Game.play_menu_music()
	InkFont.apply_title($Title as Label, TITLE_TOP)
	_preview.position = PREVIEW_RECT.position
	_preview.size = PREVIEW_RECT.size
	add_child(_preview)
	_add_fighters()
	_name.font_size = NAME_SIZE
	_name.color = PlayerPanel.NAME_COLOR
	_name.outline_color = PlayerPanel.NAME_OUTLINE
	_name.outline_size = 5
	_name.rotation = NAME_TILT
	add_child(_name)
	_make_banner()
	var start := 0
	var count := StageData.ALL_IDS.size()
	var left := roundf((480.0 - ((count - 1) * STEP_X + THUMBNAIL.x)) / 2.0)
	for i in count:
		var stage := StageData.load_stage(StageData.ALL_IDS[i])
		var tile := SlantedTile.new()
		tile.stage_id = stage.id
		tile.position = Vector2(left + i * STEP_X, ROW_TOP)
		tile.setup(THUMBNAIL, stage.background, CanvasItem.TEXTURE_FILTER_LINEAR)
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
	return _preview.get_texture()


func get_name_text() -> String:
	return _name_text


## P1's and P2's chosen characters, cut out, with rims in their colors, on either side of the
## preview (and their tags).
func _add_fighters() -> void:
	var ids: Array[String] = [Game.character_id, Game.p2_character_id]
	for p in 2:
		var character := Game.roster().find(ids[p])
		if character == null or character.portrait == null:
			continue
		var face := CharacterSelect.portrait_cutout(character.portrait)
		var picture := TextureRect.new()
		var material := ShaderMaterial.new()
		material.shader = PlayerPanel.SPLASH_SHADER
		material.set_shader_parameter("rim", CharacterSelect.PANEL_COLORS[p].lightened(0.25))
		material.set_shader_parameter("rim_width", 6.0)
		picture.material = material
		picture.texture = face
		picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_SCALE
		picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		picture.size = face.get_size() * FIGHTER_SCALE
		picture.position = FIGHTER_AT if p == 0 else Vector2(
			480.0 - FIGHTER_AT.x - picture.size.x, FIGHTER_AT.y)
		add_child(picture)
		var tag := Label.new()
		tag.set_meta(InkFont.PIXEL_ONLY, true)  # like the select screen's tags
		tag.text = Game.player_tag(p)
		tag.add_theme_font_size_override("font_size", 8)
		CharacterSelect.style_badge(tag, CharacterSelect.PANEL_COLORS[p])
		(tag.get_theme_stylebox("normal") as StyleBoxFlat).set_border_width_all(0)
		add_child(tag)
		tag.reset_size()
		tag.position = Vector2(6, FIGHTER_AT.y - 10) if p == 0 else Vector2(
			474.0 - tag.size.x, FIGHTER_AT.y - 10)


## The "GET READY" bar, hidden until a stage is chosen.
func _make_banner() -> void:
	var bar := StyleBoxFlat.new()
	bar.bg_color = CharacterSelect.READY_COLOR
	bar.skew = Vector2(0.4, 0)
	bar.border_color = CharacterSelect.READY_EDGE
	bar.border_width_top = 2
	bar.border_width_bottom = 2
	bar.shadow_color = Color(0, 0, 0, 0.5)
	bar.shadow_size = 6
	_banner.add_theme_stylebox_override("panel", bar)
	_banner.size = BANNER_RECT.size
	_banner.position = BANNER_RECT.position
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner.visible = false
	var text := Label.new()
	text.text = BANNER_TEXT
	text.add_theme_font_size_override("font_size", 20)
	text.add_theme_color_override("font_color", PlayerPanel.TEXT_COLOR)
	text.add_theme_color_override("font_outline_color", Color("#b13e53"))
	text.add_theme_constant_override("outline_size", 6)
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	text.size = BANNER_RECT.size
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner.add_child(text)
	add_child(_banner)


func is_banner_shown() -> bool:
	return _banner.visible


## The banner slides in from the right, easing out.
func _place_banner() -> void:
	var t := float(_banner_slide) / BANNER_SLIDE_TICKS
	_banner.position = BANNER_RECT.position + Vector2(BANNER_RECT.size.x * t * t, 0)


## Shows `text` as the stage's name, in capitals, as big as fits NAME_WIDTH.
func _set_name(text: String) -> void:
	_name_text = text
	var font_size := NAME_SIZE
	_name.font_size = font_size
	_name.text = text.to_upper()
	while font_size > MIN_NAME_SIZE and _name.size.x - 2 * _name.outline_size > NAME_WIDTH:
		font_size -= 1
		_name.font_size = font_size
	_name.center_on(NAME_CENTER)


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
	# The highlight stays on the chosen stage: the mouse no longer moves it.
	for tile in _tiles:
		tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Game.play_stage_announcer(Game.stage_id)
	_start_in = start_delay(Game.stage_id)
	_preview.flash()
	_banner.visible = true
	_banner_slide = BANNER_SLIDE_TICKS
	_place_banner()


func back() -> void:
	if is_starting():
		return
	Game.play_sfx("menu_back")
	Game.go_to(Game.CHARACTER_SELECT_PATH)


func _on_tile_focused(index: int) -> void:
	if is_starting():
		return
	if _sounds_on:
		Game.play_sfx("menu_move")
	var stage := StageData.load_stage(StageData.ALL_IDS[index])
	_preview.show_stage(stage.background)
	_set_name(stage.display_name)


## The screen's own tick (60 a second): counts down to the match once a stage is chosen.
func _physics_process(_delta: float) -> void:
	advance(1)


## `ticks` ticks on.
func advance(ticks: int) -> void:
	for i in ticks:
		_preview.tick()
		if _banner_slide > 0:
			_banner_slide -= 1
			_place_banner()
		if _start_in > 0:
			_start_in -= 1
			if _start_in == 0:
				Game.go_to(Game.MATCH_PATH)
