class_name NotesSelectExtra
extends SelectPoseExtra
## Nina's music notes on the character select (docs/specs/characters/nina.md#on-the-character-select):
## while she sings in her signature move, notes float out of her mouth as in the match, but only
## out to `reach`, so they stay on the panel.

## Her song (where her voice is).
@export var song: SongData
## The pose tick the singing starts on, and how long it lasts.
@export var sing_from: int = 9
@export var sing_ticks: int = 50
## How far the notes float out (game px).
@export var reach: float = 22.0


## How many notes are showing `pose_tick` ticks into her signature move.
func notes_out(pose_tick: int) -> int:
	if pose_tick < sing_from:
		return 0
	var now := pose_tick - sing_from
	var count := 0
	var n := 0
	while n * SongAbility.NOTE_EVERY <= mini(now, sing_ticks - 1):
		if now - n * SongAbility.NOTE_EVERY < SongAbility.NOTE_LIFE:
			count += 1
		n += 1
	return count


func draw(canvas: CanvasItem, _character_id: String, facing: int, pose_tick: int,
		_animation: String, _drawing: int) -> void:
	if pose_tick < sing_from:
		return
	var center := Vector2(song.voice.x * facing, song.voice.y)
	SongAbility.draw_notes(canvas, pose_tick - sing_from, 0, sing_ticks - 1, center, reach, facing)
