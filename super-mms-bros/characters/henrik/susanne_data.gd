class_name SusanneData
extends AbilityData
## Henrik's Susanne side special's tuning (docs/specs/characters/henrik.md#henrik--guitar).

## Most ticks he charges (holding B); reaching it releases by itself.
@export var charge_frames: int
## Ticks he keeps pointing after the release before he's free.
@export var point_frames: int
## She appears this far in front of his feet (px).
@export var appear_offset: float
## How far in front of where he stood she ends up: reach_min at no charge … reach_max at full (px).
@export var reach_min: float
@export var reach_max: float
## Her ticks: gliding there, winding up, punching (the hitbox is out), fading away.
@export var glide_frames: int
@export var windup_frames: int
@export var punch_frames: int
@export var fade_frames: int
## Her uppercut: its hitbox from her feet (facing right) and its hit at no charge, plus
## charge_damage and charge_knockback at full charge.
@export var uppercut: MoveData
## His point as the charge starts (docs/specs/sound.md#character-sounds); none = silent.
@export var sound: AudioStream


## Her distance in front of where he stood for charge `charge` (0…1).
func reach(charge: float) -> float:
	return lerpf(reach_min, reach_max, charge)


## Her ticks from appearing to gone.
func total_frames() -> int:
	return glide_frames + windup_frames + punch_frames + fade_frames


func create_ability() -> FighterAbility:
	return SusanneAbility.new()
