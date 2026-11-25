class_name BabyAbility
extends FighterAbility
## Nina's baby launch (docs/specs/characters/nina.md#up-special--baby-launch): her up special is the
## default jump boost (no body hitbox), and on the launch a baby is shot out under her that falls
## and hits (a Baby entity).

## True from the launch until the baby is added (in this tick's spawn_entities).
var _pending := false
## True once this up special's baby is out.
var _shot := false


func reset() -> void:
	_pending = false
	_shot = false


func on_move_started(move: StringName) -> void:
	if move == slot:
		_shot = false
		_pending = false


## The Fighter launches on frame `startup`; the baby comes out on that same tick.
func after_tick(_input: FighterInput) -> void:
	if fighter.state == Fighter.State.ATTACK and fighter.move == slot and fighter.launched \
			and not _shot:
		_shot = true
		_pending = true


func spawn_entities(match_: Match) -> void:
	if not _pending:
		return
	_pending = false
	var hit := fighter.projectile_data(fighter.stats.moveset.up_special)
	var s := fighter.size_scale()
	var baby := Baby.new()
	match_.add_entity(baby)
	baby.setup(fighter.player_index, fighter.global_position
			+ Vector2(hit.hitbox_center.x * fighter.facing, hit.hitbox_center.y) * s,
			hit.projectile_speed, (data as BabyData), hit, fighter.facing)
