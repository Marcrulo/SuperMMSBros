extends Node
## Hosts training matches for training/train.py (docs/specs/trained-cpu.md#training-runner-godot-side).
## Run headless with `--fixed-fps 60`. Each physics frame: send every match's observations and info
## rows, wait for the actions, then step every match 4 ticks. Each match sits in its own
## SubViewport with its own 2D world, so their physics never meet.
##
## Options: --port=N (default 9100), --matches=K (default 4), --seed=N, --char=<name> (the
## characters before the trainer picks any), --stats=<file> (append one JSON line per finished
## match for the balance report, training/balance.py).

const MATCH_SCENE := preload("res://match/match.tscn")
## Presentation-only children the runner leaves out.
const LEFT_OUT: Array[String] = ["HUD", "Music", "Camera2D", "KoEffects", "PauseMenu"]
const INFO_SIZE := 8
const MAX_TICKS := 18000
const CONNECT_TIMEOUT_MS := 30000

var _peer := StreamPeerTCP.new()
var _matches: Array[Match] = []
var _agents: Array[AgentController] = []
var _rng := RandomNumberGenerator.new()
var _roster: Roster
## The info rows of matches that ended this chunk (kept until sent), per match index.
var _final_info: Dictionary = {}
var _stats: Array[MatchStats] = []
var _stats_file: FileAccess = null


func _ready() -> void:
	_roster = load(Game.ROSTER_PATH) as Roster
	var port := int(_option("--port=", "9100"))
	var count := int(_option("--matches=", "4"))
	_rng.seed = int(_option("--seed=", str(randi())))
	var stats_path := _option("--stats=", "")
	if stats_path != "":
		var mode := FileAccess.READ_WRITE if FileAccess.file_exists(stats_path) else FileAccess.WRITE
		_stats_file = FileAccess.open(stats_path, mode)
		if _stats_file != null:
			_stats_file.seek_end()
	for i in count:
		_add_match(Game.character_id, Game.character_id)
	if _peer.connect_to_host("127.0.0.1", port) != OK:
		_fail("can't connect to port %d" % port)
		return
	var start := Time.get_ticks_msec()
	while _peer.get_status() == StreamPeerTCP.STATUS_CONNECTING:
		_peer.poll()
		if Time.get_ticks_msec() - start > CONNECT_TIMEOUT_MS:
			break
		OS.delay_msec(5)
	if _peer.get_status() != StreamPeerTCP.STATUS_CONNECTED:
		_fail("no trainer on port %d" % port)
		return
	_peer.set_no_delay(true)
	_peer.big_endian = false
	_started = true


var _started := false
var _sent_first := false


func _physics_process(_delta: float) -> void:
	if not _started:
		return
	if not _sent_first:
		# Physics needs one frame to register the stages before the first observation.
		_send()
		_sent_first = true
		return
	var reply := _receive()
	if reply.is_empty():
		_fail("trainer went away")
		return
	var k := _matches.size()
	for m in k:
		for p in 2:
			_agents[m * 2 + p].set_action(reply[m * 2 + p])
	for m in k:
		var match_node := _matches[m]
		for t in AgentGamepad.TICKS_PER_ACTION:
			_stats[m].before_step()
			match_node.step()
			_stats[m].after_step()
			if match_node.phase == Match.Phase.ENDED:
				break
		if match_node.phase == Match.Phase.ENDED:
			_final_info[m] = [_info(match_node, 0), _info(match_node, 1)]
			_write_stats(m)
			_reset(m, reply[2 * k + m * 2], reply[2 * k + m * 2 + 1])
	_send()


func _add_match(p1_id: String, p2_id: String) -> void:
	var viewport := SubViewport.new()
	viewport.world_2d = World2D.new()
	viewport.disable_3d = true
	viewport.size = Vector2i(2, 2)
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(viewport)
	Game.character_id = p1_id
	Game.p2_character_id = p2_id
	var match_node: Match = MATCH_SCENE.instantiate()
	match_node.auto_step = false
	match_node.countdown_ticks = 0
	match_node.max_ticks = MAX_TICKS
	for child_name in LEFT_OUT:
		var child := match_node.get_node_or_null(child_name)
		if child != null:
			match_node.remove_child(child)
			child.free()
	viewport.add_child(match_node)
	for fighter in match_node.get_fighters():
		for visuals in fighter.find_children("*", "FighterVisuals", true, false):
			visuals.process_mode = Node.PROCESS_MODE_DISABLED
	var index := _matches.size()
	_matches.append(match_node)
	for p in 2:
		var agent := AgentController.remote(p)
		_agents.append(agent)
		match_node.set_controller(p, agent)
	match_node.reset(_rng.randi())
	_stats.append(MatchStats.new(match_node))


## Starts match `m` again with the characters at roster indices `c1` and `c2`.
func _reset(m: int, c1: int, c2: int) -> void:
	var match_node := _matches[m]
	var ids := [c1, c2]
	for p in 2:
		var fighter := match_node.get_fighter(p)
		var character := _roster.characters[clampi(ids[p], 0, _roster.characters.size() - 1)]
		if fighter.character_id != character.id:
			fighter.character_id = character.id
			fighter.stats = character.fighter_stats()
	match_node.reset(_rng.randi())
	_stats[m].start()


## Player `p`'s info row: own %, own stocks, opponent %, opponent stocks, done, result from p's
## view (1 win, −1 loss, 0 otherwise), timeout, tick.
func _info(match_node: Match, p: int) -> Array[float]:
	var me := match_node.get_fighter(p)
	var other := match_node.get_fighter(1 - p)
	var done := match_node.phase == Match.Phase.ENDED
	var outcome := 0.0
	if done and match_node.winner_index != -1:
		outcome = 1.0 if match_node.winner_index == p else -1.0
	var timeout := 1.0 if done and match_node.result == Match.Result.TIMEOUT else 0.0
	return [me.percent, float(me.stocks), other.percent, float(other.stocks), 1.0 if done else 0.0,
			outcome, timeout, float(match_node.tick)]


func _write_stats(m: int) -> void:
	if _stats_file == null:
		return
	var names: Array[String] = []
	for fighter in _matches[m].get_fighters():
		var character := _roster.find(fighter.character_id)
		names.append(character.display_name if character != null else fighter.character_id)
	_stats_file.store_line(JSON.stringify(_stats[m].record(names)))
	_stats_file.flush()


func _send() -> void:
	var data := PackedFloat32Array()
	for m in _matches.size():
		var state := _matches[m].get_state()
		for p in 2:
			data.append_array(AgentObservation.build(state, p))
			var info: Array[float] = _final_info[m][p] if _final_info.has(m) else _info(_matches[m], p)
			data.append_array(PackedFloat32Array(info))
	_final_info.clear()
	_peer.put_32(data.size())
	_peer.put_data(data.to_byte_array())


## The trainer's reply: one action per match and player, then the characters for each match's
## next reset (two per match). Empty if the connection is gone.
func _receive() -> PackedInt32Array:
	var want := 4
	var header := _read_exact(want)
	if header.is_empty():
		return PackedInt32Array()
	var n := header.decode_s32(0)
	var body := _read_exact(n * 4)
	if body.is_empty() and n > 0:
		return PackedInt32Array()
	return body.to_int32_array()


func _read_exact(size: int) -> PackedByteArray:
	var out := PackedByteArray()
	while out.size() < size:
		_peer.poll()
		if _peer.get_status() != StreamPeerTCP.STATUS_CONNECTED:
			return PackedByteArray()
		var available := _peer.get_available_bytes()
		if available == 0:
			OS.delay_usec(50)
			continue
		var got: Array = _peer.get_partial_data(mini(available, size - out.size()))
		if got[0] != OK:
			return PackedByteArray()
		out.append_array(got[1])
	return out


func _option(prefix: String, default: String) -> String:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with(prefix):
			return arg.trim_prefix(prefix)
	return default


func _fail(message: String) -> void:
	printerr("training_runner: " + message)
	get_tree().quit(2)
