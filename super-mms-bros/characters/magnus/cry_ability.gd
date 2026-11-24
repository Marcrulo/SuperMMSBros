class_name CryAbility
extends FighterAbility
## Magnus's crying (docs/specs/characters/magnus.md#neutral-special--crying-water): his neutral
## special (no charge, also in the air) sheds pairs of tears, one every `interval` ticks (phase
## `cry`): one from his front eye arcing forward, one from his back eye arcing backward.

## The index of the next pair to shed.
var _next: int = 0


func _numbers() -> CryData:
	return data as CryData


func _move_data() -> MoveData:
	return fighter.stats.moveset.get(slot) as MoveData


func phases() -> Array[StringName]:
	return [&"cry"]


func reset() -> void:
	_next = 0


func pick_special(input: FighterInput, choice: StringName) -> StringName:
	return &"cry" if Fighter.special_direction(input) == slot else choice


func on_move_started(move: StringName) -> void:
	if move == &"cry":
		_next = 0


## Its move's own frames (no hitbox of its own).
func phase_data(_move: StringName) -> MoveData:
	return _move_data()


## The frame the last pair leaves on.
func _last_frame() -> int:
	return _move_data().startup + (_numbers().pairs - 1) * _numbers().interval


func phase_finished(_move: StringName) -> bool:
	return fighter.state_frame >= _last_frame() + _move_data().recovery


## The next pair leaves his eyes when its frame comes: the front eye's tear forward, the back
## eye's backward.
func spawn_entities(match_: Match) -> void:
	if not (fighter.state == Fighter.State.ATTACK and fighter.move == &"cry"):
		return
	var numbers := _numbers()
	var move_data := _move_data()
	if _next >= numbers.pairs \
			or fighter.state_frame < move_data.startup + _next * numbers.interval:
		return
	var hit := fighter.projectile_data(move_data)
	var s := fighter.size_scale()
	for i in 2:
		var eye := numbers.eyes[i]
		var side := fighter.facing * (1 if i == 0 else -1)
		var tear := Tear.new()
		match_.add_entity(tear)
		tear.setup(fighter.player_index,
				fighter.global_position + Vector2(eye.x * fighter.facing, eye.y) * s,
				Vector2(side * hit.projectile_speed, -numbers.rise_speed), numbers.gravity, hit,
				_landed)
	_next += 1


func _landed(_victim: Fighter) -> void:
	var avatar := fighter.ability(AvatarAbility) as AvatarAbility
	if avatar != null:
		avatar.light(AvatarAbility.Element.WATER)


# --- Presentation -----------------------------------------------------------------------------


## The side special's timing (the drawings come from strip()).
func phase_animation(_move: StringName) -> String:
	return "side_special"


## His cry.png strip (4 drawings): the lip wobbling, two wails swapped every `interval` ticks
## while the tears come, then a sniffle.
func strip(textures: Dictionary) -> Array:
	if not (fighter.state == Fighter.State.ATTACK and fighter.move == &"cry") \
			or not textures.has("cry"):
		return []
	var now := fighter.state_frame
	var startup := _move_data().startup
	var drawing := 3
	if now < startup:
		drawing = 0
	elif now <= _last_frame():
		drawing = 1 + ((now - startup) / _numbers().interval) % 2
	return [textures["cry"], fighter.facing, 4, drawing]


func sounds() -> Dictionary:
	return {"start": {&"cry": &"zap"}}
