class_name PaintingAbility
extends FighterAbility
## Nina's painting smash (docs/specs/characters/nina.md#nina--existentialism): the default charged
## neutral special, swinging a painting. The first time the swing's hit lands the painting breaks:
## from then on the move is drawn with the broken painting, and PaintingShards burst out of the
## hit point. Breaking changes nothing in the fight; it's only what's drawn.

## True once this swing's painting broke (until the next neutral special).
var _broken := false


func is_broken() -> bool:
	return _broken


func _swinging() -> bool:
	return fighter.state == Fighter.State.ATTACK and fighter.move == &"neutral_special"


func reset() -> void:
	_broken = false


## Every neutral special has a new painting.
func on_move_started(move: StringName) -> void:
	if move == &"neutral_special_charge":
		_broken = false


func on_charge_released(_charge: float) -> void:
	_broken = false


## After the hits: the first opponent this swing registered (has_hit) and sent into hitstun
## breaks the painting; a shielded one is still shielding, so a block leaves it whole. (The
## fighter's own move hits don't go through on_hit_dealt.)
func end_step(match_: Match) -> void:
	if not _swinging() or _broken:
		return
	for victim in match_.get_fighters():
		if victim == fighter or not fighter.has_hit(victim.player_index) \
				or victim.state != Fighter.State.HITSTUN:
			continue
		_broken = true
		var hitbox := fighter.get_hitbox_rect()
		var hit := hitbox.intersection(victim.get_hurtbox_rect())
		var shards := PaintingShards.new()
		match_.add_entity(shards)
		shards.setup(fighter.player_index, (hit if hit.has_area() else hitbox).get_center(),
				fighter.facing)
		return


# --- Presentation -----------------------------------------------------------------------------


## Once broken, the swing is drawn from the broken strip (the same drawings, the same timing).
func strip(textures: Dictionary) -> Array:
	if not _broken or not _swinging() or not textures.has("neutral_special_broken"):
		return []
	var timing: Dictionary = FighterVisuals.ANIMATIONS["neutral_special"]
	var frame := FighterVisuals.frame_index(timing.ticks, timing.loop, fighter.state_frame)
	return [textures["neutral_special_broken"], fighter.facing, timing.ticks.size(), frame]
