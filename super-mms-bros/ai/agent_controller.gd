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
## Its handicaps (docs/specs/trained-cpu.md#difficulty); null plays as Hard does.
var difficulty: CpuDifficulty = null
var gamepad := AgentGamepad.new()
## The action being held (index into the gamepad's actions).
var action: int = 0
## The observation its latest decision came from (for tests).
var decided_from := PackedFloat32Array()
var _ticks: int = 0
## With a reaction delay: the observations of the last reaction_ticks + 1 ticks, oldest first.
var _seen: Array[PackedFloat32Array] = []


func _init(index: int = 0, agent_policy: AgentPolicy = null,
		match_rng: RandomNumberGenerator = null, cpu_difficulty: CpuDifficulty = null) -> void:
	player_index = index
	policy = agent_policy
	rng = match_rng
	difficulty = cpu_difficulty


## A remote agent: training_runner.gd sets each action with set_action().
static func remote(index: int) -> AgentController:
	return AgentController.new(index)


func is_remote() -> bool:
	return policy == null


func set_action(new_action: int) -> void:
	action = new_action
	gamepad.set_action(new_action)


func get_input(state: RefCounted) -> FighterInput:
	if not is_remote() and state is MatchSnapshot:
		var snapshot := state as MatchSnapshot
		var delay := difficulty.reaction_ticks if difficulty != null else 0
		if delay > 0:
			_seen.append(AgentObservation.build(snapshot, player_index))
			if _seen.size() > delay + 1:
				_seen.pop_front()
		if _ticks % AgentGamepad.TICKS_PER_ACTION == 0:
			_decide(snapshot, delay)
	_ticks += 1
	return gamepad.next_input()


## A new action from the observation `delay` ticks old (the oldest kept, early on), unless it
## hesitates and keeps holding the last one (never on its first decision).
func _decide(snapshot: MatchSnapshot, delay: int) -> void:
	var hesitate := difficulty.hesitate_chance if difficulty != null else 0.0
	if hesitate > 0.0 and _ticks > 0 and _roll() < hesitate:
		return
	decided_from = _seen[0] if delay > 0 else AgentObservation.build(snapshot, player_index)
	set_action(_sample(policy.scores(decided_from)))


func reset() -> void:
	_ticks = 0
	action = 0
	_seen.clear()
	gamepad.reset()


func _roll() -> float:
	return rng.randf() if rng != null else randf()


## softmax(scores / temperature), not normalized: each action's weight.
static func weights(scores: PackedFloat32Array, temperature: float = 1.0) -> PackedFloat32Array:
	var top := scores[0]
	for s in scores:
		top = maxf(top, s)
	var result := PackedFloat32Array()
	result.resize(scores.size())
	for i in scores.size():
		result[i] = exp((scores[i] - top) / temperature)
	return result


## Picks an action with probability softmax(scores / temperature).
func _sample(scores: PackedFloat32Array) -> int:
	var chances := weights(scores, difficulty.temperature if difficulty != null else 1.0)
	var total := 0.0
	for w in chances:
		total += w
	var roll := _roll() * total
	for i in chances.size():
		roll -= chances[i]
		if roll <= 0.0:
			return i
	return chances.size() - 1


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
## `cpu` (the trained CPU at model `level`, playing at `cpu_difficulty`; the dummy if there's no
## model).
static func for_option(kind: String, index: int, level: int, match_rng: RandomNumberGenerator,
		dir: String = MODELS_DIR, cpu_difficulty: CpuDifficulty = null) -> Controller:
	match kind:
		"human":
			return KeyboardController.new()
		"cpu":
			var path := model_path(level, dir)
			var loaded := AgentPolicy.load_file(path) if path != "" else null
			if loaded != null:
				return AgentController.new(index, loaded, match_rng, cpu_difficulty)
			push_warning("No trained CPU model in %s; P%d is the dummy" % [dir, index + 1])
			return ScriptedController.new()
		_:
			return ScriptedController.new()
