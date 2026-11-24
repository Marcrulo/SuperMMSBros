class_name PlayerPanel
extends Control
## One player's panel on the character select (docs/specs/menus.md#character-select): a square
## with a border in the player's color, a tag ("P1", "CPU"), the fighter big and animated, and its
## name. Counts its own ticks: the screen calls tick() once per physics step. Presentation only.

const SIZE := Vector2(110, 160)
const SQUARE := Color("#333c57")
const BORDER := 2
## The border and tag turn this color for FLASH_TICKS when the character locks in.
const FLASH_COLOR := Color("#f4f4f4")
const FLASH_TICKS := 12
## Where the fighter's feet go, in the panel.
const FEET := Vector2(55, 130)
const TAG_TOP := 4.0
const TEXT_COLOR := Color("#f4f4f4")
const NAME_TOP := 134.0
## A name too wide for the panel (less this margin each side) gets a smaller font, down to MIN_NAME_SIZE.
const NAME_MARGIN := 3.0
const MIN_NAME_SIZE := 8
var player_color: Color = SelectTile.HIGHLIGHT

var _frame := StyleBoxFlat.new()
var _tag := Label.new()
var _preview := FighterPreview.new()
var _name := Label.new()
## The name's font size before fitting (the ink font makes it bigger than asked).
var _name_size := 16
var _flash := 0
## Ticks of the pose still to play (0 = not posing).
var _pose_left := 0


## Builds the panel: `tag` on top, in `color`, the fighter facing `facing`.
func setup(tag: String, color: Color, facing: int) -> void:
	player_color = color
	size = SIZE
	custom_minimum_size = SIZE
	# A wide drawing (a weapon mid-swing) stays inside the panel.
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.bg_color = SQUARE
	_frame.set_border_width_all(BORDER)
	var square := Panel.new()
	square.add_theme_stylebox_override("panel", _frame)
	square.size = SIZE
	square.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(square)
	_preview.size = SIZE
	_preview.feet = FEET
	_preview.facing = facing
	add_child(_preview)
	_tag.text = tag
	_label(_tag, 8, TAG_TOP)
	# Text first: the ink font is given to a label as it enters the tree.
	_name.text = ""
	_label(_name, 16, NAME_TOP)
	_name_size = _name.get_theme_font_size("font_size")
	_set_flash(0)


func _label(label: Label, font_size: int, top: float) -> void:
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", TEXT_COLOR)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.position = Vector2(-10, top)
	label.size = Vector2(SIZE.x + 20, font_size)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(label)


## Shows `character` (null = an empty slot: no fighter, "Coming soon") idling, in its colors.
func show_character(character: CharacterData) -> void:
	_pose_left = 0
	_preview.silhouette = false
	_preview.set_character(character)
	_preview.play_idle()
	_set_name(CharacterSelect.name_for(character))


## Shows `character_id` idling as a flat silhouette, unnamed (a choice not made yet).
func show_silhouette(character_id: String) -> void:
	_pose_left = 0
	_preview.silhouette = true
	_preview.set_character(null)
	_preview.character_id = character_id
	_preview.play_idle()
	_set_name("")


## Shows `character` doing its signature move (docs/specs/menus.md#signature-moves), with the
## panel flashing.
func lock_in(character: CharacterData) -> void:
	show_character(character)
	var pose := SelectPose.of(character)
	_preview.play_pose(pose)
	_pose_left = pose.total_ticks()
	_set_flash(FLASH_TICKS)


## One tick on: the animation, the flash, and back to idle when the signature move is over.
func tick() -> void:
	_preview.tick()
	if _flash > 0:
		_set_flash(_flash - 1)
	if _pose_left > 0:
		_pose_left -= 1
		if _pose_left == 0:
			_preview.play_idle()


func _set_flash(ticks: int) -> void:
	_flash = ticks
	var color := FLASH_COLOR if ticks > 0 else player_color
	_frame.border_color = color
	_tag.add_theme_color_override("font_color", color)


func is_flashing() -> bool:
	return _flash > 0


func get_preview() -> FighterPreview:
	return _preview


func get_tag_text() -> String:
	return _tag.text


## Shows `text` as the name, in the biggest font size up to the usual one that fits the panel.
func _set_name(text: String) -> void:
	_name.text = text
	var font := _name.get_theme_font("font")
	var shown := text.to_upper() if _name.uppercase else text
	var font_size := _name_size
	while font_size > MIN_NAME_SIZE and font.get_string_size(shown, HORIZONTAL_ALIGNMENT_LEFT, -1,
			font_size).x > SIZE.x - 2 * NAME_MARGIN:
		font_size -= 1
	_name.add_theme_font_size_override("font_size", font_size)


func get_name_size() -> int:
	return _name.get_theme_font_size("font_size")


func get_name_text() -> String:
	return _name.text
