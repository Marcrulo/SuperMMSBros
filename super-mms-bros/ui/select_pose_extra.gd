class_name SelectPoseExtra
extends Resource
## What the game draws around a fighter in the match (a held prop, ropes, a flame), drawn on a
## character select panel (docs/specs/menus.md#signature-moves). A character's own extra extends
## this and overrides draw() (over the fighter) and/or draw_behind() (under it).


## Draws on `canvas`: origin at the feet, in game px (scaled like the fighter), mirrored by the
## extra itself when `facing` is -1, as in the match. `pose_tick`: ticks since the signature move
## started (1 = its first tick; 0 = it hasn't since the character showed). `animation` and
## `drawing`: what the fighter shows now.
func draw(_canvas: CanvasItem, _character_id: String, _facing: int, _pose_tick: int,
		_animation: String, _drawing: int) -> void:
	pass


## The same, drawn behind the fighter (a halo behind the head).
func draw_behind(_canvas: CanvasItem, _character_id: String, _facing: int, _pose_tick: int,
		_animation: String, _drawing: int) -> void:
	pass
