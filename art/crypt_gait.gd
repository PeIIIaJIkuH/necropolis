extends RefCounted

const SETTLE := 0.18
const STRIDE := {"giant": 108.0, "hound": 64.0}
const SUPPORT := {"giant": 0.67, "hound": 0.46}
const LIFT := {"giant": 7.0, "hound": 4.0}
# Entries contain the foot's local center and its offset within the stride.
const STANCES := {
	"giant": [Vector2(16, 0), Vector2(28, 0.5)],
	"hound": [Vector2(-6, 0.12), Vector2(8, 0.62), Vector2(-8, 0), Vector2(6, 0.5)],
}
const WALK_STANCE := [Vector2(-1.2, 0), Vector2(1.2, 0.5)]

var last_seen: float
var last_position: float
var x: float
var kind: String
var pixel: float
var stride: float
var support: float
var phase: float
var weight := 1.0
var stance: Array
var _moving := true
var _transition_time: float
var _transition_weight := 1.0


func _init(actor_kind: String, position: float, time: float) -> void:
	kind = actor_kind
	pixel = 4.0 if kind == "giant" else 2.0
	stride = STRIDE.get(kind, 64.0)
	support = SUPPORT.get(kind, 0.64)
	stance = STANCES.get(kind, WALK_STANCE)
	_transition_time = time
	update(position, time, true)


func update(position: float, time: float, moving: bool) -> void:
	if _moving != moving:
		_transition_time = time
		_transition_weight = weight
		# The last simulation tick can reach contact and clear moving together.
		if not moving:
			x = position
		_moving = moving
	if moving:
		x = position
	phase = fposmod(-x / stride, 1.0)
	last_seen = time
	last_position = position
	weight = lerpf(_transition_weight, 1.0 if moving else 0.0,
		smoothstep(0.0, SETTLE, time - _transition_time))


func leg_phase(index: int) -> float:
	var placement: Vector2 = stance[index]
	return fposmod(phase + placement.y, 1.0)


func foot(index: int) -> Vector2i:
	var placement: Vector2 = stance[index]
	var step := leg_phase(index)
	# The planted world position is constant: local X increases as the actor walks left.
	var offset := placement.x * pixel + stride * (step - support * 0.5)
	var height := 0.0
	if step > support:
		var swing := (step - support) / (1.0 - support)
		# Interpolate between world-space plants with zero velocity at both ends.
		offset -= stride * smoothstep(0.0, 1.0, swing)
		var lift: float = LIFT.get(kind, 4.6)
		height = pow(sin(swing * PI), 2.0) * lift * weight
	# Snap the world foot before subtracting the snapped root so the stone never flickers.
	return Vector2i(roundi((x + offset) / pixel) - roundi(x / pixel), -roundi(height))


static func knee(hip: Vector2i, ankle: Vector2i, lift: int) -> Vector2i:
	var middle := (hip + ankle) / 2
	return middle + Vector2i(-2 - roundi(lift * 0.6), -roundi(lift * 0.25))
