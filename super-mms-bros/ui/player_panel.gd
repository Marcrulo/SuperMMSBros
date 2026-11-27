class_name PlayerPanel
extends Control
## One player's half of the character select (docs/specs/menus.md#character-select): the
## character's big cut-out portrait (splash art) with a rim in the player's color on a slanted
## stripe, the fighter big and animated in front of it, a tag ("P1", "CPU") and the name, big and
## slanted. The portrait slides in when the character changes and everything flashes on lock-in.
## Counts its own ticks: the screen calls tick() once per physics step. Presentation only.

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
const SPLASH_SHADER := preload("res://ui/splash_art.gdshader")

var player_color: Color = SelectTile.HIGHLIGHT

var _splash := TextureRect.new()
var _splash_material := ShaderMaterial.new()
var _mystery := BrushText.new()
var _tag := Label.new()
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
	_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_tag)
	_tag.reset_size()
	_tag.position = TAG_AT if _side == 1 else Vector2(SIZE.x - TAG_AT.x - _tag.size.x, TAG_AT.y)
	_set_flash(0)
	_place()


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
