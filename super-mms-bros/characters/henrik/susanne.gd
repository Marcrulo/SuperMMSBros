class_name Susanne
extends MatchEntity
## Henrik's secretary Susanne (docs/specs/characters/henrik.md#henrik--guitar): summoned by his
## side special, she glides forward to her spot (farther with more charge), winds up, throws an
## uppercut (stronger with more charge) and fades away. Floats; not solid, can't be hit. Added by
## SusanneAbility, advanced by the Match; drawing only reads.

## Her picture (docs/specs/characters/henrik.md#pointing-and-susanne): 4 drawings of 64×64.
const DRAWINGS := 4
const AURA := Color(0.71, 0.47, 1.0, 0.5)
## Ticks she takes to fade in (drawing only).
const APPEAR_TICKS := 4

var data: SusanneData
## 1 = facing right (punches right), -1 = left.
var facing: int = 1
## 0…1, how long he charged.
var charge: float = 0.0
## Ticks since she appeared.
var age: int = 0

var _start_x: float
var _target_x: float
## Her uppercut with this charge's power.
var _hit_data: MoveData
## The player indices her uppercut has hit already.
var _hit: Array[int] = []
var _texture: Texture2D


func setup(owner: int, facing_side: int, at: Vector2, target_x: float, charge_amount: float,
		susanne_data: SusanneData, character_id: String) -> void:
	owner_index = owner
	facing = facing_side
	global_position = at
	_start_x = at.x
	_target_x = target_x
	charge = charge_amount
	data = susanne_data
	var u := data.uppercut
	_hit_data = u.duplicate() as MoveData
	_hit_data.damage = u.damage + u.charge_damage * charge
	_hit_data.base_knockback = u.base_knockback + u.charge_knockback * charge
	var path := FighterVisuals.SPRITES_DIR + character_id + "/susanne.png"
	_texture = load(path) as Texture2D if ResourceLoader.exists(path) else null


func removed_with_owner() -> bool:
	return true


## One tick: glides to her spot (easing out), then stays for the windup, punch and fade.
func advance(match_: Match) -> void:
	age += 1
	var t := clampf(float(age) / data.glide_frames, 0.0, 1.0)
	global_position.x = lerpf(_start_x, _target_x, 1.0 - (1.0 - t) * (1.0 - t))
	if age == data.glide_frames + data.windup_frames:
		match_.owner_sound.emit(owner_index, &"burst")
	queue_redraw()


func is_finished(_match: Match) -> bool:
	return age >= data.total_frames()


## True while her uppercut's hitbox is out.
func is_punching() -> bool:
	var from := data.glide_frames + data.windup_frames
	return age >= from and age < from + data.punch_frames


## The uppercut's hitbox in world coordinates, mirrored to her facing.
func get_hitbox_rect() -> Rect2:
	var u := data.uppercut
	var center := global_position + Vector2(u.hitbox_center.x * facing, u.hitbox_center.y)
	return Rect2(center - u.hitbox_size / 2.0, u.hitbox_size)


## Her uppercut's hit values (with the charge).
func hit_data() -> MoveData:
	return _hit_data


func collect_hits(match_: Match, hits: Array[Dictionary]) -> void:
	if not is_punching():
		return
	var box := get_hitbox_rect()
	for victim in match_.get_fighters():
		if victim.player_index == owner_index or victim.player_index in _hit \
				or not victim.can_be_hit():
			continue
		if box.intersects(victim.get_hurtbox_rect()):
			hits.append({
				"victim": victim,
				"move": _hit_data,
				"side": facing,
				"attacker_x": global_position.x,
				"register": func(index: int) -> void: _hit.append(index),
			})


## Her drawing now: 0 gliding, 1 winding up, 2 punching, 3 after.
func drawing() -> int:
	if age < data.glide_frames:
		return 0
	if age < data.glide_frames + data.windup_frames:
		return 1
	if is_punching():
		return 2
	return 3


## How solid she looks, 0…1: fading in, then out after the punch.
func shown() -> float:
	var fade_from := data.glide_frames + data.windup_frames + data.punch_frames
	if age >= fade_from:
		return 1.0 - clampf(float(age - fade_from) / data.fade_frames, 0.0, 1.0)
	return clampf(float(age + 1) / APPEAR_TICKS, 0.0, 1.0)


func _draw() -> void:
	if _texture != null:
		var width := FighterVisuals.frame_width(_texture, DRAWINGS)
		var height := FighterVisuals.frame_size(_texture)
		var rect := FighterVisuals.frame_rect(width, height)
		var region := Rect2(drawing() * width, 0, width, height)
		var alpha := shown()
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(facing, 1))
		var aura := Color(AURA, AURA.a * alpha)
		for step: Vector2 in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1)]:
			draw_texture_rect_region(_texture, Rect2(rect.position + step, rect.size), region, aura)
		draw_texture_rect_region(_texture, rect, region, Color(1, 1, 1, alpha))
		draw_set_transform(Vector2.ZERO)
	if FighterVisuals.show_boxes and is_punching():
		var box := get_hitbox_rect()
		box.position -= global_position
		draw_rect(box, FighterVisuals.HITBOX_ACTIVE_COLOR)
