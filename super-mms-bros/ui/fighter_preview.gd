class_name FighterPreview
extends Control
## A fighter drawn big and animated on a menu (docs/specs/menus.md#character-select), from its
## sprite strips, feet at `feet`. Plays one animation (or a signature move), counted in ticks:
## whoever owns it calls tick() once per physics step. A character's SelectPoseExtra is drawn over
## it. Presentation only.

## Game px per sprite pixel of a 64 px frame: 6 screen px each in the default 1440×810 window.
const SCALE := 2.0
## Menu px per match game px (a 64 px frame is drawn 48 game px tall in the match): for extras.
const EXTRA_SCALE := SCALE / (FighterVisuals.DRAWN_SIZE / 64.0)
## A silhouette is this flat color.
const SILHOUETTE := Color("#29366f")
const FLAT_SHADER := """
shader_type canvas_item;
uniform vec4 flat_color : source_color;
void fragment() {
	COLOR = vec4(flat_color.rgb, texture(TEXTURE, UV).a * flat_color.a);
}
"""

## Whose strips to draw ("" = nothing).
var character_id: String = ""
## 1 = facing right (as drawn), -1 = left (its own facing-left strip if it has one, else mirrored).
var facing: int = 1:
	set(value):
		facing = value
		queue_redraw()
## Drawn as a flat SILHOUETTE shape instead of in its colors.
var silhouette: bool = false:
	set(value):
		silhouette = value
		material = _flat_material() if value else null
		queue_redraw()
## Where the feet go (bottom center of the frame), in this control's own coordinates.
var feet: Vector2 = Vector2.ZERO
## The animation playing (a FighterVisuals.ANIMATIONS name, or one of the character's own strips).
var animation: String = "idle"
## Drawn over the fighter (null: nothing).
var extra: SelectPoseExtra

var _durations: Array = FighterVisuals.ANIMATIONS["idle"]["ticks"]
var _loop: bool = true
## The drawing shown at each step (empty: step i shows drawing i).
var _steps: Array[int] = []
## How many drawings the strip has.
var _strip_drawings: int = 4
## Ticks into the animation (1 = its first tick).
var _ticks: int = 1
## Ticks since the signature move started (0 = not since the character showed).
var _pose_tick: int = 0
## The signature move's step sideways and length (SelectPose.shift_x, total_ticks()).
var _shift: float = 0.0
var _pose_ticks: int = 0
## The extra's canvases, over and behind the fighter: at the feet, scaled to match game px.
var _extra_canvas := _ExtraCanvas.new()
var _behind_canvas := _ExtraCanvas.new()

static var _flat: ShaderMaterial = null


static func _flat_material() -> ShaderMaterial:
	if _flat == null:
		var shader := Shader.new()
		shader.code = FLAT_SHADER
		_flat = ShaderMaterial.new()
		_flat.shader = shader
		_flat.set_shader_parameter("flat_color", SILHOUETTE)
	return _flat


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_extra_canvas.preview = self
	add_child(_extra_canvas)
	_behind_canvas.preview = self
	_behind_canvas.behind = true
	_behind_canvas.show_behind_parent = true
	add_child(_behind_canvas)


## Shows `character` (null: nothing) with its extra; the signature move not started.
func set_character(character: CharacterData) -> void:
	character_id = character.id if character != null else ""
	extra = SelectPose.of(character).extra if character != null else null
	_pose_tick = 0
	_shift = 0.0
	queue_redraw()


## True when the extra is drawn now (it isn't on a silhouette).
func draws_extra() -> bool:
	return extra != null and not silhouette and character_id != ""


func pose_tick() -> int:
	return _pose_tick


## Plays `name` from its first drawing: each drawing shown its `durations` ticks, looping or
## holding the last one.
func play(name: String, durations: Array, loop: bool) -> void:
	animation = name
	_durations = durations
	_loop = loop
	_steps = []
	_strip_drawings = durations.size()
	_ticks = 1
	queue_redraw()


## Plays a signature move from its first drawing (holding the last one), and starts counting
## pose_tick().
func play_pose(pose: SelectPose) -> void:
	play(pose.animation, pose.durations(), false)
	_steps = pose.steps()
	_strip_drawings = pose.drawing_count()
	_pose_tick = 1
	_shift = pose.shift_x
	_pose_ticks = pose.total_ticks()


## How far the fighter has stepped from `feet` (during a signature move with a shift_x).
func feet_offset() -> Vector2:
	if _shift == 0.0 or _pose_tick < 1 or _pose_tick > _pose_ticks:
		return Vector2.ZERO
	var amount := minf(minf(_pose_tick, _pose_ticks + 1 - _pose_tick) / float(SelectPose.SHIFT_TICKS), 1.0)
	return Vector2(_shift * facing * amount, 0.0)


## Plays the character's idle loop.
func play_idle() -> void:
	play("idle", FighterVisuals.ANIMATIONS["idle"]["ticks"], true)


## One tick on.
func tick() -> void:
	_ticks += 1
	if _pose_tick > 0:
		_pose_tick += 1
	queue_redraw()
	_extra_canvas.queue_redraw()
	_behind_canvas.queue_redraw()


## Which drawing of the strip is showing.
func drawing() -> int:
	var step := FighterVisuals.frame_index(_durations, _loop, _ticks)
	return _steps[step] if not _steps.is_empty() else step


func _draw() -> void:
	if character_id == "":
		return
	var strip := FighterVisuals.strip_for(FighterVisuals.textures_for(character_id), animation,
		facing)
	var texture: Texture2D = strip[0]
	if texture == null:
		return
	var width := FighterVisuals.frame_width(texture, _strip_drawings)
	var height := FighterVisuals.frame_size(texture)
	# A 48 px frame is drawn as big as a 64 px one, as in the match.
	var s := SCALE * FighterVisuals.pixel_scale(height) / FighterVisuals.pixel_scale(64)
	draw_set_transform(feet + feet_offset(), 0.0, Vector2(s * strip[1], s))
	draw_texture_rect_region(texture, Rect2(-width / 2.0, -height, width, height),
		Rect2(drawing() * width, 0, width, height))
	draw_set_transform(Vector2.ZERO)
	for canvas in [_extra_canvas, _behind_canvas]:
		canvas.position = feet + feet_offset()
		canvas.scale = Vector2(EXTRA_SCALE, EXTRA_SCALE)
		canvas.queue_redraw()


func get_front_canvas() -> Node2D:
	return _extra_canvas


func get_behind_canvas() -> Node2D:
	return _behind_canvas


## Draws the preview's extra over (or behind) the fighter, in match game px from the feet.
class _ExtraCanvas extends Node2D:
	var preview: FighterPreview
	var behind := false

	func _draw() -> void:
		if preview == null or not preview.draws_extra():
			return
		if behind:
			preview.extra.draw_behind(self, preview.character_id, preview.facing,
				preview.pose_tick(), preview.animation, preview.drawing())
		else:
			preview.extra.draw(self, preview.character_id, preview.facing, preview.pose_tick(),
				preview.animation, preview.drawing())
