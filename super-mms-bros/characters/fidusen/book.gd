class_name Book
extends MatchEntity
## Fidusen's thrown book (docs/specs/characters/fidusen.md#fidusen--banana-book-vine): thrown
## upward at an angle, it falls with its own gravity, spinning, and hits the first other fighter it
## touches (or is blocked by a shield), then is gone. It's also gone when it lands on the main
## platform (it passes through the pass-through ones), out of the blast zone or after its lifetime.
## Added by BookAbility, advanced by the Match one tick at a time; drawing only reads.

const DELTA := 1.0 / 60.0
## Its picture (3 drawings, each turned further: it spins) is drawn at this scale.
const SCALE := 0.75
## Ticks per drawing.
const FRAME_TICKS := 4

## 1 = thrown right, -1 = thrown left.
var direction: int = 1
## Ticks since it appeared.
var age: int = 0
## The throw's values: speed, lifetime, size, damage and knockback.
var data: MoveData

var _velocity := Vector2.ZERO
var _gravity := 0.0
var _landed := false
var _texture: Texture2D


func setup(owner: int, thrown: int, at: Vector2, move_data: MoveData, book: BookData,
		character_id: String) -> void:
	owner_index = owner
	direction = thrown
	global_position = at
	data = move_data
	_gravity = book.gravity
	var a := deg_to_rad(book.angle_deg)
	_velocity = Vector2(cos(a) * thrown, -sin(a)) * data.projectile_speed
	var path := FighterVisuals.SPRITES_DIR + character_id + "/projectile.png"
	_texture = load(path) as Texture2D if ResourceLoader.exists(path) else null


func advance(match_: Match) -> void:
	var before := global_position
	_velocity.y += _gravity * DELTA
	global_position += _velocity * DELTA
	age += 1
	_landed = global_position.y >= match_.get_stage().floor_below(before)
	queue_redraw()


func is_finished(match_: Match) -> bool:
	return _landed or age >= data.projectile_lifetime \
			or not match_.get_stage().blast_zone.has_point(global_position)


func removed_with_owner() -> bool:
	return true


func get_hitbox_rect() -> Rect2:
	return Rect2(global_position - data.hitbox_size / 2.0, data.hitbox_size)


func collect_hits(match_: Match, hits: Array[Dictionary]) -> void:
	for victim in match_.get_fighters():
		if victim.player_index == owner_index or not victim.can_be_hit():
			continue
		if get_hitbox_rect().intersects(victim.get_hurtbox_rect()):
			hits.append({
				"victim": victim,
				"move": data,
				"side": direction,
				"attacker_x": global_position.x,
				"register": func(_victim_index: int) -> void: match_.remove_entity(self),
			})
			return


func _draw() -> void:
	if _texture != null:
		var px := _texture.get_height()
		var frame := int(age / float(FRAME_TICKS)) % 3
		var size := px * SCALE
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(direction, 1))
		draw_texture_rect_region(_texture, Rect2(-size / 2.0, -size / 2.0, size, size),
			Rect2(frame * px, 0, px, px))
		draw_set_transform(Vector2.ZERO)
	if FighterVisuals.show_boxes:
		var box := get_hitbox_rect()
		box.position -= global_position
		draw_rect(box, FighterVisuals.HITBOX_ACTIVE_COLOR)
