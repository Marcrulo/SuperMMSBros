class_name FartAbility
extends FighterAbility
## Magnus's fart burst (docs/specs/characters/magnus.md#up-special--fart-burst-air): his up
## special stays the default move; on the tick before he launches (the move's last startup frame)
## it leaves a FartCloud behind him and farts.

## His fart's sound, by name (sounds()).
const FART := &"magnus_fart"


func _numbers() -> FartData:
	return data as FartData


## The tick before the launch: the cloud where his behind is, and the sound.
func spawn_entities(match_: Match) -> void:
	var move_data := fighter.stats.moveset.get(slot) as MoveData
	if not (fighter.state == Fighter.State.ATTACK and fighter.move == slot
			and fighter.state_frame == move_data.startup):
		return
	var numbers := _numbers()
	var cloud := FartCloud.new()
	match_.add_entity(cloud)
	cloud.setup(fighter.player_index, fighter.global_position
			+ Vector2(numbers.offset.x * fighter.facing, numbers.offset.y) * fighter.size_scale(),
			numbers.cloud_ticks, fighter.size_scale())
	match_.owner_sound.emit(fighter.player_index, FART)


## The fart's sound file (docs/specs/sound.md#character-sounds).
func sounds() -> Dictionary:
	var sound := _numbers().sound
	return {"streams": {FART: sound}} if sound != null else {}
