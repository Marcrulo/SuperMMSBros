class_name CpuDifficulty
extends Resource
## How well the trained CPU plays (docs/specs/trained-cpu.md#difficulty): Hard is the model as it
## is; Easy and Medium add handicaps (seeing the match late, hesitating, less sure choices), so they
## still play the game, only worse.

enum { EASY, MEDIUM, HARD }
const COUNT := 3
const PATHS: Array[String] = ["res://ai/difficulty/easy.tres", "res://ai/difficulty/medium.tres",
		"res://ai/difficulty/hard.tres"]

## Shown on the character select's difficulty chip.
@export var display_name: String = "Hard"
## It decides from what the match looked like this many ticks ago.
@export_range(0, 60) var reaction_ticks: int = 0
## At each decision, the chance it doesn't decide anew and keeps holding its last action.
@export_range(0.0, 1.0) var hesitate_chance: float = 0.0
## The scores are divided by this before the softmax: above 1 its choices are less sure.
@export_range(0.5, 5.0) var temperature: float = 1.0


## The difficulty `level` (EASY, MEDIUM or HARD; clamped).
static func of(level: int) -> CpuDifficulty:
	return load(PATHS[clampi(level, 0, COUNT - 1)]) as CpuDifficulty


## EASY, MEDIUM or HARD for its name in any case ("easy"), or -1 for an unknown name.
static func level_named(level_name: String) -> int:
	for level in COUNT:
		if of(level).display_name.to_lower() == level_name.to_lower():
			return level
	return -1
