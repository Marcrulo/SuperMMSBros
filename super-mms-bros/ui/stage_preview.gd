class_name StagePreview
extends Control
## The big preview on the stage select (docs/specs/menus.md#stage-select): the highlighted stage's
## background in a slanted frame with a glowing border. A new stage slides in from the right and
## fades up; choosing one flashes it white. Counts its own ticks: the screen calls tick() once per
## physics step. Presentation only.

## How far the top edge sits right of the bottom edge.
const SLANT := 24.0
const EDGE := Color("#1a1c2c")
const GLOW := Color("#ef7d57")
const BORDER := Color("#ffcd75")
const SLIDE := 30.0
const SLIDE_TICKS := 8
const FLASH_TICKS := 14

var _texture: Texture2D
## The stage before, drawn under the new one while it slides in.
var _old_texture: Texture2D
var _slide := 0
var _flash := 0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


## Shows `texture` (sliding in, unless it's the first).
func show_stage(texture: Texture2D) -> void:
	if texture == _texture:
		return
	_old_texture = _texture
	_texture = texture
	_slide = SLIDE_TICKS if _old_texture != null else 0
	queue_redraw()


func flash() -> void:
	_flash = FLASH_TICKS
	queue_redraw()


func is_flashing() -> bool:
	return _flash > 0


func get_texture() -> Texture2D:
	return _texture


func tick() -> void:
	if _slide > 0:
		_slide -= 1
		queue_redraw()
	if _flash > 0:
		_flash -= 1
		queue_redraw()


## The frame: a parallelogram leaning right, grown by `grow` all round.
func frame_points(grow: float = 0.0) -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(SLANT - grow, -grow), Vector2(size.x + grow, -grow),
		Vector2(size.x - SLANT + grow, size.y + grow), Vector2(-grow, size.y + grow)])


func _draw() -> void:
	var frame := frame_points()
	for i in 3:
		var glow := frame_points(2.0 + i * 2.0)
		glow.append(glow[0])
		draw_polyline(glow, Color(GLOW, 0.35 - i * 0.1), 3.0)
	draw_colored_polygon(frame, EDGE)
	var t := float(_slide) / SLIDE_TICKS
	if _old_texture != null and _slide > 0:
		_draw_picture(frame, _old_texture, Vector2.ZERO, Color(1, 1, 1, t))
	if _texture != null:
		_draw_picture(frame, _texture, Vector2(SLIDE * t * t, 0), Color(1, 1, 1, 1.0 - t * t))
	if _flash > 0:
		draw_colored_polygon(frame, Color(1, 1, 1, float(_flash) / FLASH_TICKS * 0.8))
	var outline := frame_points(-1.0)
	outline.append(outline[0])
	draw_polyline(outline, BORDER, 2.0)


## `texture` across the frame, cropped to its shape (the middle band of the picture, as wide as it),
## `offset` px along inside it.
func _draw_picture(frame: PackedVector2Array, texture: Texture2D, offset: Vector2,
		color: Color) -> void:
	var tex_size := texture.get_size()
	var shown := Vector2(tex_size.x, tex_size.x * size.y / size.x)
	var top := (tex_size.y - shown.y) / 2.0
	var uvs := PackedVector2Array()
	for point in frame:
		var at := point - offset
		uvs.append(Vector2(at.x / size.x * shown.x, top + at.y / size.y * shown.y) / tex_size)
	draw_polygon(frame, PackedColorArray([color, color, color, color]), uvs, texture)
