class_name PlayerPanel
extends Control
## One player's half of the character select (docs/specs/menus.md#character-select): the
## character's big cut-out portrait (splash art) with a rim in the player's color on a slanted
## stripe, the fighter big and animated in front of it, a tag ("P1", "CPU") and the name, big and
## slanted. The portrait slides in when the character changes and everything flashes on lock-in.
## For a CPU, a difficulty chip sits next to the tag. Clicking the tag or the chip tells the screen
## (tag_clicked, difficulty_clicked). Counts its own ticks: the screen calls tick() once per physics
## step. Presentation only.

signal tag_clicked
signal difficulty_clicked

const SIZE := Vector2(240, 152)
const FLASH_COLOR := Color("#f4f4f4")
const FLASH_TICKS := 12
## The portrait: drawn at this scale, its top-left corner here (P1; P2 is mirrored across the panel).
const SPLASH_SCALE := 0.54
const SPLASH_AT := Vector2(4, -1)
## The portrait slides in from this far out over SLIDE_TICKS.
const SLIDE := 46.0
const SLIDE_TICKS := 9
## Where the fighter's feet go (P1; mirrored for P2).
const FEET := Vector2(176, 146)
## The slanted stripe behind the portrait: its top-left x, width and lean.
const STRIPE_X := 18.0
const STRIPE_WIDTH := 84.0
const STRIPE_LEAN := 40.0
const TAG_AT := Vector2(4, 4)
## The difficulty chip: this far inside the tag.
const CHIP_GAP := 4.0
const CHIP_COLOR := Color("#1a1c2c")
const CHIP_ACTIVE_EDGE := Color("#f4f4f4")
const TEXT_COLOR := Color("#f4f4f4")
const NAME_COLOR := Color("#ffcd75")
const NAME_OUTLINE := Color("#1a1c2c")
## The name: its middle (P1; mirrored for P2), tilt and size.
const NAME_CENTER := Vector2(98, 27)
const NAME_TILT := -0.1
const NAME_SIZE := 30
## A name wider than this gets a smaller font, down to MIN_NAME_SIZE.
const NAME_WIDTH := 150.0
const NAME_MARGIN := 3.0
const MIN_NAME_SIZE := 12
## The info plate (difficulty and style): its bottom corner at the panel's outer side (P1; mirrored
## for P2).
const INFO_CORNER := Vector2(2, 150)
## The "?" shown in place of a portrait not chosen yet.
const MYSTERY_SIZE := 96
## Off for now: the info plate (difficulty, mobility, power) is hidden; it was a lot to take in
## (docs/specs/menus.md#character-select). Its values are still worked out.
const SHOW_INFO := false
const SPLASH_SHADER := preload("res://ui/splash_art.gdshader")

var player_color: Color = SelectTile.HIGHLIGHT

var _splash := TextureRect.new()
var _splash_material := ShaderMaterial.new()
var _mystery := BrushText.new()
var _tag := Label.new()
var _chip := Label.new()
var _chip_style := StyleBoxFlat.new()
var _chip_name := ""
var _chip_active := false
var _preview := FighterPreview.new()
var _name := BrushText.new()
var _info := CharacterInfo.new()
## The name as given (the panel shows it in capitals).
var _name_text := ""
var _flash := 0
var _slide := 0
## 1 for P1 (left side), -1 for P2 (right side, mirrored).
var _side := 1
## Ticks of the pose still to play (0 = not posing).
var _pose_left := 0


## Builds the panel: `tag` on top, in `color`, the fighter facing `facing` (1 = P1's side, -1 = P2's).
func setup(tag: String, color: Color, facing: int) -> void:
	player_color = color
	_side = facing
	size = SIZE
	custom_minimum_size = SIZE
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	_splash_material.shader = SPLASH_SHADER
	_splash_material.set_shader_parameter("rim", color.lightened(0.25))
	_splash.material = _splash_material
	_splash.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_splash.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_splash.stretch_mode = TextureRect.STRETCH_SCALE
	_splash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_splash)

	_mystery.font_size = MYSTERY_SIZE
	_mystery.color = color.darkened(0.35)
	_mystery.outline_color = Color(color.lightened(0.2), 0.8)
	_mystery.outline_size = 3
	_mystery.text = "?"
	add_child(_mystery)

	_preview.size = SIZE
	_preview.feet = _mirror(FEET)
	_preview.facing = facing
	add_child(_preview)

	_name.font_size = NAME_SIZE
	_name.color = NAME_COLOR
	_name.outline_color = NAME_OUTLINE
	_name.outline_size = 5
	_name.rotation = NAME_TILT * _side
	add_child(_name)

	_info.line_color = color
	_info.visible = false
	add_child(_info)

	_tag.text = tag
	_tag.add_theme_font_size_override("font_size", 8)
	_tag.add_theme_color_override("font_color", TEXT_COLOR)
	var badge := StyleBoxFlat.new()
	badge.bg_color = color
	badge.skew = Vector2(0.3, 0)
	badge.content_margin_left = 5
	badge.content_margin_right = 5
	badge.content_margin_top = 1
	badge.content_margin_bottom = 1
	_tag.add_theme_stylebox_override("normal", badge)
	_tag.mouse_filter = Control.MOUSE_FILTER_STOP
	_tag.gui_input.connect(_on_click.bind(tag_clicked))
	# Its text changes (CPU ↔ P1/P2): always the pixel font, which has digits.
	_tag.set_meta(InkFont.PIXEL_ONLY, true)
	_tag.text = tag
	add_child(_tag)

	_chip.add_theme_font_size_override("font_size", 8)
	_chip.add_theme_color_override("font_color", NAME_COLOR)
	_chip_style.bg_color = CHIP_COLOR
	_chip_style.skew = Vector2(0.3, 0)
	_chip_style.border_color = color
	_chip_style.set_border_width_all(1)
	_chip_style.content_margin_left = 5
	_chip_style.content_margin_right = 5
	_chip_style.content_margin_top = 1
	_chip_style.content_margin_bottom = 1
	_chip.add_theme_stylebox_override("normal", _chip_style)
	_chip.mouse_filter = Control.MOUSE_FILTER_STOP
	_chip.gui_input.connect(_on_click.bind(difficulty_clicked))
	_chip.visible = false
	_chip.text = "MEDIUM"  # letters only: the brush font, when present
	add_child(_chip)
	set_tag(tag)
	_set_flash(0)
	_place()


func _on_click(event: InputEvent, clicked: Signal) -> void:
	var button := event as InputEventMouseButton
	if button != null and button.pressed and button.button_index == MOUSE_BUTTON_LEFT:
		clicked.emit()
		accept_event()


## The tag's text ("P1" or "CPU"), at the panel's top outer corner, with the chip just inside it.
func set_tag(text: String) -> void:
	_tag.text = text
	_tag.reset_size()
	_tag.position = TAG_AT if _side == 1 else Vector2(SIZE.x - TAG_AT.x - _tag.size.x, TAG_AT.y)
	_place_chip()


## Shows the difficulty chip with `difficulty_name` (hidden: `shown` off), with arrows either side
## and a white edge while it's being chosen (`active`).
func show_difficulty(shown: bool, difficulty_name: String = "", active: bool = false) -> void:
	_chip.visible = shown
	_chip_name = difficulty_name.to_upper()
	_chip_active = active
	_chip.text = _chip_name
	_chip_style.border_color = CHIP_ACTIVE_EDGE if active else player_color
	_chip_style.bg_color = player_color.darkened(0.45) if active else CHIP_COLOR
	_place_chip()


func _place_chip() -> void:
	_chip.reset_size()
	var x := _tag.position.x + _tag.size.x + CHIP_GAP if _side == 1 else \
			_tag.position.x - CHIP_GAP - _chip.size.x
	_chip.position = Vector2(x, _tag.position.y)
	queue_redraw()


## `point` on P1's side, or mirrored across the panel on P2's.
func _mirror(point: Vector2) -> Vector2:
	return point if _side == 1 else Vector2(SIZE.x - point.x, point.y)


## Shows `character` (null = an empty slot: no fighter, "Coming soon") idling, in its colors.
func show_character(character: CharacterData) -> void:
	var changed := character == null or _preview.character_id != character.id or _preview.silhouette
	_pose_left = 0
	_preview.silhouette = false
	_preview.set_character(character)
	_preview.play_idle()
	_set_name(CharacterSelect.name_for(character))
	_info.show_character(character)
	_info.visible = _info.visible and SHOW_INFO
	var face: Texture2D = null
	if character != null and character.portrait != null:
		face = CharacterSelect.portrait_cutout(character.portrait)
	_set_splash(face, false)
	if changed:
		_slide = SLIDE_TICKS
	_place()


## Shows `character_id` idling as a flat silhouette with a "?" for a portrait, named `title` (none:
## a choice not made yet; "Random" for the Random card).
func show_silhouette(character_id: String, title: String = "") -> void:
	_pose_left = 0
	_preview.silhouette = true
	_preview.set_character(null)
	_preview.character_id = character_id
	_preview.play_idle()
	_set_name(title)
	_info.show_character(null)
	_set_splash(null, true)
	_place()


func _set_splash(face: Texture2D, mystery: bool) -> void:
	_splash.texture = face
	_splash.visible = face != null
	_mystery.visible = mystery
	if face != null:
		_splash.size = face.get_size() * SPLASH_SCALE


## Shows `character` doing its signature move (docs/specs/menus.md#signature-moves), with the
## panel flashing.
func lock_in(character: CharacterData) -> void:
	show_character(character)
	var pose := SelectPose.of(character)
	_preview.play_pose(pose)
	_pose_left = pose.total_ticks()
	_set_flash(FLASH_TICKS)


## One tick on: the animation, the slide, the flash, and back to idle when the signature move is
## over.
func tick() -> void:
	_preview.tick()
	if _flash > 0:
		_set_flash(_flash - 1)
	if _slide > 0:
		_slide -= 1
		_place()
	if _pose_left > 0:
		_pose_left -= 1
		if _pose_left == 0:
			_preview.play_idle()
	queue_redraw()


## Puts the portrait (sliding in from the outer edge) and the name where they go this tick.
func _place() -> void:
	var t := float(_slide) / SLIDE_TICKS
	var out := SLIDE * t * t
	var splash_size := _splash.size
	var at := SPLASH_AT if _side == 1 else Vector2(SIZE.x - SPLASH_AT.x - splash_size.x, SPLASH_AT.y)
	_splash.position = at - Vector2(out * _side, 0)
	_splash.modulate.a = 1.0 - t
	_mystery.center_on(_mirror(Vector2(SPLASH_AT.x + 221 * SPLASH_SCALE / 2.0, 70)))
	_name.center_on(_mirror(NAME_CENTER) - Vector2(out * 1.6 * _side, 0))
	_name.modulate.a = 1.0 - t
	var corner := INFO_CORNER if _side == 1 else Vector2(SIZE.x - INFO_CORNER.x - _info.size.x, INFO_CORNER.y)
	_info.place_bottom_left(corner - Vector2(out * 1.6 * _side, 0))
	_info.modulate.a = 1.0 - t


func _draw() -> void:
	# The slanted stripe behind the portrait, in the player's color.
	var lean := STRIPE_LEAN
	var points := PackedVector2Array([
		Vector2(STRIPE_X + lean, 0), Vector2(STRIPE_X + lean + STRIPE_WIDTH, 0),
		Vector2(STRIPE_X + STRIPE_WIDTH, SIZE.y), Vector2(STRIPE_X, SIZE.y)])
	var thin := PackedVector2Array([
		Vector2(STRIPE_X + lean + STRIPE_WIDTH + 6, 0), Vector2(STRIPE_X + lean + STRIPE_WIDTH + 12, 0),
		Vector2(STRIPE_X + STRIPE_WIDTH + 12, SIZE.y), Vector2(STRIPE_X + STRIPE_WIDTH + 6, SIZE.y)])
	for shape in [points, thin]:
		var mirrored := PackedVector2Array()
		for point in shape:
			mirrored.append(_mirror(point))
		var top := Color(player_color, 0.55)
		var bottom := Color(player_color.darkened(0.5), 0.0)
		draw_polygon(mirrored, PackedColorArray([top, top, bottom, bottom]))
	# A glow on the floor under the fighter.
	var feet := _mirror(FEET)
	for i in 4:
		var r := Vector2(44, 7) * (1.0 - i * 0.22)
		draw_set_transform(feet, 0, Vector2(r.x / r.y, 1))
		draw_circle(Vector2.ZERO, r.y, Color(player_color.lightened(0.3), 0.18))
	draw_set_transform(Vector2.ZERO)
	# While the difficulty is being chosen: arrows either side of its chip.
	if is_difficulty_active():
		var middle := _chip.position.y + _chip.size.y / 2.0
		var left := _chip.position.x - 2.0
		var right := _chip.position.x + _chip.size.x + 4.0
		draw_colored_polygon(PackedVector2Array([Vector2(left, middle - 3),
				Vector2(left, middle + 3), Vector2(left - 4, middle)]), CHIP_ACTIVE_EDGE)
		draw_colored_polygon(PackedVector2Array([Vector2(right, middle - 3),
				Vector2(right, middle + 3), Vector2(right + 4, middle)]), CHIP_ACTIVE_EDGE)


func _set_flash(ticks: int) -> void:
	_flash = ticks
	var color := FLASH_COLOR if ticks > 0 else player_color
	var badge := _tag.get_theme_stylebox("normal") as StyleBoxFlat
	if badge != null:
		badge.bg_color = color
	_tag.add_theme_color_override("font_color", player_color if ticks > 0 else TEXT_COLOR)
	_splash_material.set_shader_parameter("flash", float(ticks) / FLASH_TICKS * 0.8)


func is_flashing() -> bool:
	return _flash > 0


func get_preview() -> FighterPreview:
	return _preview


func get_info() -> CharacterInfo:
	return _info


func get_tag_text() -> String:
	return _tag.text


func is_difficulty_shown() -> bool:
	return _chip.visible


func is_difficulty_active() -> bool:
	return _chip.visible and _chip_active


## The difficulty's name as shown, without the arrows ("" when hidden).
func get_difficulty_text() -> String:
	return _chip_name if _chip.visible else ""


func get_splash() -> Texture2D:
	return _splash.texture if _splash.visible else null


## Shows `text` as the name, in the biggest font size up to the usual one that fits NAME_WIDTH.
func _set_name(text: String) -> void:
	_name_text = text
	var font_size := NAME_SIZE
	_name.font_size = font_size
	_name.text = text.to_upper()
	while font_size > MIN_NAME_SIZE and _name.size.x - 2 * _name.outline_size > NAME_WIDTH:
		font_size -= 1
		_name.font_size = font_size


func get_name_size() -> int:
	return _name.font_size


func get_name_text() -> String:
	return _name_text
