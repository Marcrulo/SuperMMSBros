class_name AngryAbility
extends FighterAbility
## Magnus's angry earth smash (docs/specs/characters/magnus.md#down-special--angry-earth-smash-earth):
## the default down special (dive, burst) drawn from his angry.png strip, the same poses with a
## red, furious face. Only a look.

## The angry strip: the down special's 5 drawings, then the dive's.
const DRAWINGS := 6
const DIVE_DRAWING := 5


func strip(textures: Dictionary) -> Array:
	if fighter.state != Fighter.State.ATTACK or not textures.has("angry"):
		return []
	match fighter.move:
		&"down_special":
			var timing: Dictionary = FighterVisuals.ANIMATIONS["down_special"]
			var drawing := FighterVisuals.frame_index(timing.ticks, timing.loop,
					FighterVisuals.animation_ticks(fighter.state, fighter.state_frame))
			return [textures["angry"], fighter.facing, DRAWINGS, drawing]
		&"down_special_dive":
			return [textures["angry"], fighter.facing, DRAWINGS, DIVE_DRAWING]
	return []
