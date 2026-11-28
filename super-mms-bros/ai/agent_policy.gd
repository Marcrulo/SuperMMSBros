class_name AgentPolicy
extends RefCounted
## The trained CPU's network, run in GDScript: an MLP with tanh between layers that turns an
## observation into one score per action (docs/specs/trained-cpu.md#policy). Loaded from the
## model JSON that training/export.py writes.

const FORMAT := 1

var obs_size: int = 0
var actions: int = 0
## Per layer: weights (row-major [out][in]), biases, and the layer's input and output sizes.
var _weights: Array[PackedFloat32Array] = []
var _biases: Array[PackedFloat32Array] = []
var _ins: Array[int] = []
var _outs: Array[int] = []


## The policy in the model file at `path`, or null (with an error) if it can't be read or
## doesn't fit `expected_obs_size` (pass 0 to skip that check).
static func load_file(path: String, expected_obs_size: int = AgentObservation.SIZE) -> AgentPolicy:
	if not FileAccess.file_exists(path):
		push_error("AgentPolicy: no model at %s" % path)
		return null
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not data is Dictionary or int(data.get("format", 0)) != FORMAT:
		push_error("AgentPolicy: %s is not a model file" % path)
		return null
	return from_dict(data, expected_obs_size, path)


static func from_dict(data: Dictionary, expected_obs_size: int, source: String = "") -> AgentPolicy:
	var policy := AgentPolicy.new()
	policy.obs_size = int(data.obs_size)
	policy.actions = int(data.actions)
	if expected_obs_size > 0 and policy.obs_size != expected_obs_size:
		push_error("AgentPolicy: %s expects %d inputs, the game gives %d" % [source,
				policy.obs_size, expected_obs_size])
		return null
	var sizes: Array[int] = [policy.obs_size]
	for h: Variant in data.hidden:
		sizes.append(int(h))
	sizes.append(policy.actions)
	var layers: Array = data.layers
	if layers.size() != sizes.size() - 1:
		push_error("AgentPolicy: %s has the wrong number of layers" % source)
		return null
	for i in layers.size():
		var w := _floats(layers[i], "w")
		var b := _floats(layers[i], "b")
		if w.size() != sizes[i] * sizes[i + 1] or b.size() != sizes[i + 1]:
			push_error("AgentPolicy: %s layer %d has the wrong size" % [source, i])
			return null
		policy._weights.append(w)
		policy._biases.append(b)
		policy._ins.append(sizes[i])
		policy._outs.append(sizes[i + 1])
	return policy


## A layer's weights ("w") or biases ("b"): a plain list, or base64 little-endian float32 ("w64").
static func _floats(layer: Dictionary, key: String) -> PackedFloat32Array:
	if layer.has(key + "64"):
		return Marshalls.base64_to_raw(layer[key + "64"]).to_float32_array()
	return PackedFloat32Array(layer.get(key, []))


## One score per action for observation `obs` (higher = more likely).
func scores(obs: PackedFloat32Array) -> PackedFloat32Array:
	var x := obs
	var last := _weights.size() - 1
	for l in _weights.size():
		var w := _weights[l]
		var n_in := _ins[l]
		var n_out := _outs[l]
		var y := _biases[l].duplicate()
		var row := 0
		for o in n_out:
			var sum := y[o]
			for i in n_in:
				sum += w[row + i] * x[i]
			y[o] = tanh(sum) if l != last else sum
			row += n_in
		x = y
	return x
