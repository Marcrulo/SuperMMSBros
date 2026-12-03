class_name SunAbility
extends FighterAbility
## Michael's little sun (docs/specs/characters/michael.md#michael-bech--little-sun): his up special
## becomes the phase `sun` (the move's own frames, no hitbox of its own), on the ground or in the
## air, with no lift and no HELPLESS. He raises his hand; after `raise_frames` a sun is out above it
## until the move's startup ends, and its heat aura (collect_hits) burns whoever touches it, each
## fighter again every `heat_interval` ticks. Each sun that comes out adds to his sunburn, which a
## shader on his visuals shows (presentation only); every spawn clears it.

const PHASE := &"sun"
## His own strip (`fighter_sun.png`, 4 drawings; the shared up special has 3).
const STRIP := "sun"
const DRAWINGS := 4

## His skin colors as drawn (skin, shade, light, stubble; tools/fighter64_looks.py) and the same
## fully burnt; the shader moves the first toward the second by his sunburn.
const SKIN: Array[Color] = [Color8(240, 128, 112), Color8(196, 92, 84), Color8(250, 166, 146),
	Color8(214, 104, 94)]
const BURNT: Array[Color] = [Color8(226, 56, 44), Color8(168, 30, 30), Color8(244, 96, 80),
	Color8(196, 44, 38)]
const SUNBURN_SHADER := preload("res://characters/michael/sunburn.gdshader")

# --- The sun's look (presentation only) ---
const SUN_RADIUS := 6.0
## Ticks the sun takes to grow when it comes out, and to shrink as he lowers his hand.
const GROW_TICKS := 6
const RAYS := 8
const RAY_LENGTH := 4.0
const SUN_CORE := Color8(255, 246, 170)
const SUN_BODY := Color8(255, 208, 40)
const SUN_RIM := Color8(244, 128, 20)
const GLOW := Color(1.0, 0.55, 0.1)
const GLOW_RADIUS := 30.0
## The flare: a ring bursting out of the sun to the aura's edge over FLARE_TICKS.
const FLARE_TICKS := 8

## Suns that came out since the last spawn (gameplay state; only the look reads it).
var suns: int = 0
## Ticks left before the aura can burn each fighter again, by player index.
var _cooldown: Dictionary[int, int] = {}
## True once this move's sun has come out (it counts once).
var _counted: bool = false
## His visuals' sunburn shader (made on first draw; presentation only).
var _material: ShaderMaterial = null


func _numbers() -> SunData:
	return data as SunData


func _move() -> MoveData:
	return fighter.stats.moveset.get(slot) as MoveData


func phases() -> Array[StringName]:
	return [PHASE]


func reset() -> void:
	suns = 0
	_cooldown.clear()
	_counted = false


func pick_special(input: FighterInput, choice: StringName) -> StringName:
	return PHASE if Fighter.special_direction(input) == slot else choice


func replaces(move: StringName) -> bool:
	return move == slot


func on_move_started(move: StringName) -> void:
	if move == PHASE:
		_counted = false


func move_tick(_input: FighterInput) -> bool:
	return fighter.move == PHASE


## Its move's own frames (no hitbox).
func phase_data(_move_name: StringName) -> MoveData:
	return _move()


func phase_finished(_move_name: StringName) -> bool:
	return fighter.state_frame >= _move().total_frames()


## True on the frames the sun is out (its aura burns).
func is_out() -> bool:
	return _in_sun() and fighter.state_frame > _numbers().raise_frames \
		and fighter.state_frame <= _move().startup


## The sun's last frame out: it flares (`flare_hit`).
func is_flaring() -> bool:
	return _in_sun() and fighter.state_frame == _move().startup and _numbers().flare_hit != null


func _in_sun() -> bool:
	return fighter.state == Fighter.State.ATTACK and fighter.move == PHASE


## His sunburn, 0 (as drawn) … 1 (fully burnt), one step per sun.
func burn() -> float:
	var steps := _numbers().burn_steps
	return mini(suns, steps) / float(steps)


## The sun's center in the world.
func sun_center() -> Vector2:
	var at := _numbers().heat_hit.hitbox_center
	return fighter.global_position + Vector2(at.x * fighter.facing, at.y) * fighter.size_scale()


# --- The Match's step -------------------------------------------------------------------------


## The heat aura's burns this tick.
func collect_hits(match_: Match, hits: Array[Dictionary]) -> void:
	if not is_out():
		return
	var heat := _numbers().heat_hit
	var flaring := is_flaring()
	if flaring:
		heat = _numbers().flare_hit
	var aura := fighter.hitbox_rect_of(heat)
	var center := sun_center()
	for victim in match_.get_fighters():
		if victim == fighter or not victim.can_be_hit() \
				or (_cooldown.has(victim.player_index) and not flaring):
			continue
		if not aura.intersects(victim.get_hurtbox_rect()):
			continue
		var dx := victim.get_center().x - center.x
		hits.append({
			"victim": victim,
			"move": heat,
			"side": fighter.facing if is_zero_approx(dx) else int(signf(dx)),
			"attacker_x": center.x,
			"register": _register_burn,
		})


func _register_burn(victim_index: int) -> void:
	# Counted down from the end of this step: burnt on tick t, again on tick t + heat_interval.
	_cooldown[victim_index] = _numbers().heat_interval


## The burn timers count down; a sun that came out this step counts toward his sunburn.
func end_step(_match: Match) -> void:
	for index: int in _cooldown.keys():
		_cooldown[index] -= 1
		if _cooldown[index] <= 0:
			_cooldown.erase(index)
	if is_out() and not _counted:
		_counted = true
		suns += 1


# --- Presentation (only reads) ----------------------------------------------------------------


func phase_animation(_move_name: StringName) -> String:
	return String(slot)


## Which drawing of his strip shows `ticks` ticks into the move: raising (0) to 5, hand up (1) to
## 10, squinting under the sun (2) to 50, lowering (3).
static func sun_drawing(ticks: int) -> int:
	if ticks <= 5:
		return 0
	if ticks <= 10:
		return 1
	if ticks <= 50:
		return 2
	return 3


func drawing(animation: String, frame: int) -> int:
	if not _in_sun() or animation != String(slot):
		return frame
	return mini(sun_drawing(fighter.state_frame), 2)


## His own 4-drawing strip.
func strip(textures: Dictionary) -> Array:
	if not _in_sun() or not textures.has(STRIP):
		return []
	var own := FighterVisuals.strip_for(textures, STRIP, fighter.facing)
	return [own[0], own[1], DRAWINGS, sun_drawing(fighter.state_frame)]


## The shader that shows his sunburn, with its amount set to now.
func sunburn_material() -> ShaderMaterial:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = SUNBURN_SHADER
		var skin := PackedVector3Array()
		var burnt := PackedVector3Array()
		for i in SKIN.size():
			skin.append(Vector3(SKIN[i].r, SKIN[i].g, SKIN[i].b))
			burnt.append(Vector3(BURNT[i].r, BURNT[i].g, BURNT[i].b))
		_material.set_shader_parameter("skin", skin)
		_material.set_shader_parameter("burnt", burnt)
	_material.set_shader_parameter("burn", burn())
	return _material


## How big the sun is now, 0…1: growing as it comes out, shrinking as he lowers his hand.
func _sun_size() -> float:
	if not _in_sun():
		return 0.0
	var startup := _move().startup
	var out := fighter.state_frame - _numbers().raise_frames
	if out < 1:
		return 0.0
	if fighter.state_frame <= startup:
		return minf(out / float(GROW_TICKS), 1.0)
	return maxf(1.0 - (fighter.state_frame - startup) / float(GROW_TICKS), 0.0)


## The sun in his canvas (origin at the feet).
func _sun_at() -> Vector2:
	var at := _numbers().heat_hit.hitbox_center
	return Vector2(at.x * fighter.facing, at.y) * fighter.size_scale()


## The heat glow, behind him; also keeps his visuals' sunburn shader up to date.
func draw_behind(visuals: FighterVisuals, _animation: String, _frame: int) -> void:
	if visuals.material != sunburn_material():
		visuals.material = _material
	var size := _sun_size()
	if size <= 0.0:
		return
	var pulse := 0.5 + 0.5 * sin(fighter.state_frame * 0.25)
	var center := _sun_at()
	var r := GLOW_RADIUS * fighter.size_scale() * size
	visuals.draw_circle(center, r, Color(GLOW, 0.10 + 0.05 * pulse))
	visuals.draw_circle(center, r * 0.65, Color(GLOW, 0.10 + 0.05 * pulse))


## The sun over his head, between his raised hands.
func draw(visuals: FighterVisuals, _animation: String, _frame: int) -> void:
	_draw_flare(visuals)
	var size := _sun_size()
	if size <= 0.0:
		return
	draw_sun(visuals, _sun_at(), SUN_RADIUS * fighter.size_scale() * size, fighter.state_frame)


## A little sun of radius `r` at `at`, its rays turned by `ticks`.
static func draw_sun(canvas: CanvasItem, at: Vector2, r: float, ticks: int) -> void:
	var turn := ticks * 0.05
	for i in RAYS:
		var a := turn + TAU * i / RAYS
		var dir := Vector2(cos(a), sin(a))
		canvas.draw_line(at + dir * (r + 1.0), at + dir * (r + 1.0 + RAY_LENGTH * r / SUN_RADIUS),
			SUN_BODY, 1.0)
	canvas.draw_circle(at, r, SUN_RIM)
	canvas.draw_circle(at, r * 0.8, SUN_BODY)
	canvas.draw_circle(at + Vector2(-0.2, -0.2) * r, r * 0.45, SUN_CORE)


## The flare (presentation): from the sun's last frame out, a bright ring grows from the sun to
## the aura's edge and fades.
func _draw_flare(visuals: FighterVisuals) -> void:
	if not _in_sun() or _numbers().flare_hit == null:
		return
	var t := fighter.state_frame - _move().startup
	if t < 0 or t >= FLARE_TICKS:
		return
	var k := (t + 1) / float(FLARE_TICKS)
	var edge := _numbers().flare_hit.hitbox_size.x / 2.0 * fighter.size_scale()
	var fade := 1.0 - k
	visuals.draw_circle(_sun_at(), edge * k, Color(GLOW, 0.25 * fade))
	visuals.draw_arc(_sun_at(), edge * k, 0.0, TAU, 32, Color(SUN_CORE, fade), 2.0)
