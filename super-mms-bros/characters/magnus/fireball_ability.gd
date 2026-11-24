class_name FireballAbility
extends FighterAbility
## Magnus's fireball (docs/specs/characters/magnus.md#side-special--fireball-fire): his side
## special (the default move: turning first, frames from its MoveData) throws a Fireball entity
## instead of the default projectile, one at a time, aimed at the head of the nearest foe in front
## of him and in range (else straight ahead).

## His fireball's sound, by name (sounds()).
const FIRE := &"magnus_fire"

## His last fireball (it may be gone already: see _has_fireball()).
var _fireball_out: Fireball = null


func _move_data() -> MoveData:
	return fighter.stats.moveset.get(slot) as MoveData


func replaces(move: StringName) -> bool:
	return move == slot


## Side+B does nothing while his fireball is out.
func pick_special(input: FighterInput, choice: StringName) -> StringName:
	if Fighter.special_direction(input) != slot:
		return choice
	return Fighter.NO_MOVE if _has_fireball() else choice


## True while his fireball is still in the match.
func _has_fireball() -> bool:
	return is_instance_valid(_fireball_out) and not _fireball_out.removed


func reset() -> void:
	_fireball_out = null


func spawn_entities(match_: Match) -> void:
	var move_data := _move_data()
	if not (fighter.state == Fighter.State.ATTACK and fighter.move == slot
			and fighter.state_frame == move_data.startup):
		return
	var at := fighter.global_position + Vector2(move_data.hitbox_center.x * fighter.facing,
			move_data.hitbox_center.y) * fighter.size_scale()
	var hit := fighter.projectile_data(move_data)
	var ball := Fireball.new()
	match_.add_entity(ball)
	ball.setup(fighter.player_index, _aim(match_, at, hit), at, hit,
			(data as FireballData).flicker_ticks, _landed)
	_fireball_out = ball
	match_.owner_sound.emit(fighter.player_index, FIRE)


## The fireball's velocity from `at`: straight at the head of the nearest other fighter (not
## KO'd) in front of him within reach (how far it can fly), else straight ahead.
func _aim(match_: Match, at: Vector2, hit: MoveData) -> Vector2:
	var reach := hit.projectile_speed * hit.projectile_lifetime / 60.0
	var nearest := INF
	var target := Vector2.ZERO
	for other in match_.get_fighters():
		if other == fighter or other.state == Fighter.State.KO:
			continue
		var head := head_of(other)
		var distance := at.distance_to(head)
		if (head.x - fighter.global_position.x) * fighter.facing > 0.0 \
				and distance <= reach and distance < nearest:
			nearest = distance
			target = head
	if nearest == INF or target == at:
		return Vector2(fighter.facing * hit.projectile_speed, 0.0)
	return (target - at).normalized() * hit.projectile_speed


## Where a fighter's head is: the middle of its hurtbox, head_from_top of its height down from
## the top.
func head_of(other: Fighter) -> Vector2:
	var box := other.get_hurtbox_rect()
	var down := box.size.y * (data as FireballData).head_from_top
	return Vector2(box.get_center().x, box.position.y + down)


func _landed(_victim: Fighter) -> void:
	var avatar := fighter.ability(AvatarAbility) as AvatarAbility
	if avatar != null:
		avatar.light(AvatarAbility.Element.FIRE)


## The fireball's sound file (docs/specs/sound.md#character-sounds).
func sounds() -> Dictionary:
	var sound := (data as FireballData).sound
	return {"streams": {FIRE: sound}} if sound != null else {}
