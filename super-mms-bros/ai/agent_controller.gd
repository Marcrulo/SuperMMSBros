class_name AgentController
extends Controller
## The trained CPU (docs/specs/trained-cpu.md#policy): every 4 ticks it picks one of the gamepad's
## actions and holds it. Local: it runs its AgentPolicy on the snapshot and samples an action with
## the Match's seeded RNG. Remote (training): the training runner sets the action.

const MODELS_DIR := "res://ai/models/"
const LEVELS := 5
const DEFAULT_LEVEL := 5

var player_index: int = 0
var policy: AgentPolicy = null
## Remote agents leave this null; local ones sample with it (the Match's RNG).
var rng: RandomNumberGenerator = null
var gamepad := AgentGamepad.new()
## The action being held (index into the gamepad's actions).
var action: int = 0
var _ticks: int = 0


func _init(index: int = 0, agent_policy: AgentPolicy = null, match_rng: RandomNumberGenerator = null) -> void:
	player_index = index
	policy = agent_policy
	rng = match_rng


## A remote agent: training_runner.gd sets each action with set_action().
static func remote(index: int) -> AgentController:
	return AgentController.new(index)


func is_remote() -> bool:
	return policy == null


func set_action(new_action: int) -> void:
	action = new_action
	gamepad.set_action(new_action)


func get_input(state: RefCounted) -> FighterInput:
	if not is_remote() and _ticks % AgentGamepad.TICKS_PER_ACTION == 0 and state is MatchSnapshot:
		set_action(_sample(policy.scores(AgentObservation.build(state as MatchSnapshot, player_index))))
	_ticks += 1
	return gamepad.next_input()


func reset() -> void:
	_ticks = 0
	action = 0
	gamepad.reset()


## Picks an action with probability softmax(scores).
func _sample(scores: PackedFloat32Array) -> int:
	var top := scores[0]
	for s in scores:
		top = maxf(top, s)
	var total := 0.0
	var weights := PackedFloat32Array()
	weights.resize(scores.size())
	for i in scores.size():
		weights[i] = exp(scores[i] - top)
		total += weights[i]
	var roll := (rng.randf() if rng != null else randf()) * total
	for i in weights.size():
		roll -= weights[i]
		if roll <= 0.0:
			return i
	return weights.size() - 1


## The model file of difficulty `level` (1–5); if it's missing, the highest level present; ""
## if there's no model at all.
static func model_path(level: int, dir: String = MODELS_DIR) -> String:
	var wanted := dir + "level_%d.json" % level
	if FileAccess.file_exists(wanted):
		return wanted
	for l in range(LEVELS, 0, -1):
		var path := dir + "level_%d.json" % l
		if FileAccess.file_exists(path):
			return path
	return ""


## The controller a `--p1=`/`--p2=` choice names: `human` (keyboard), `dummy` (does nothing) or
## `cpu` (the trained CPU at `level`; the dummy if there's no model).
static func for_option(kind: String, index: int, level: int, match_rng: RandomNumberGenerator,
		dir: String = MODELS_DIR) -> Controller:
	match kind:
		"human":
			return KeyboardController.new()
		"cpu":
			var path := model_path(level, dir)
			var loaded := AgentPolicy.load_file(path) if path != "" else null
			if loaded != null:
				return AgentController.new(index, loaded, match_rng)
			push_warning("No trained CPU model in %s; P%d is the dummy" % [dir, index + 1])
			return ScriptedController.new()
		_:
			return ScriptedController.new()
