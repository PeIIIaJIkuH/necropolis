extends SceneTree

const Art := preload("res://art/crypt_art.gd")
const Gait := preload("res://art/crypt_gait.gd")
const Run := preload("res://game/run.gd")
const SAMPLE := Run.STEP / 4.0

var failed := false


func _initialize() -> void:
	for kind in ["peasant", "militia", "hunter", "elder", "giant", "hound", "knight"]:
		_check_stride(kind)
		_check_stop(kind)
	_check_knee()
	quit(1 if failed else 0)


func _check_stride(kind: String) -> void:
	var art := Art.new()
	var speed: float = Run.STATS[kind][4]
	var x := 1101.3
	var gait := art._enemy_gait(kind, 1, x, true)
	var legs := 4 if kind == "hound" else 2
	var previous_x: Array[float] = []
	var previous_phase: Array[float] = []
	for leg in legs:
		previous_x.append(_world_x(gait, leg, x))
		previous_phase.append(gait.leg_phase(leg))
	var planted_drift := 0.0
	var reverse_drift := 0.0
	var largest_step := 0.0
	var lift_samples := 0
	var landings := 0
	for frame in range(1, 360):
		x -= speed * SAMPLE
		art._arena_time = frame * SAMPLE
		gait = art._enemy_gait(kind, 1, x, true)
		var on_ground := false
		for leg in legs:
			var step := gait.leg_phase(leg)
			var world_x := _world_x(gait, leg, x)
			var delta := world_x - previous_x[leg]
			var planted := step <= gait.support
			if planted:
				on_ground = true
				_check(gait.foot(leg).y == 0, kind + " lifted its supporting foot")
			else:
				lift_samples += int(gait.foot(leg).y < 0)
			if planted and step >= previous_phase[leg]:
				planted_drift = maxf(planted_drift, absf(delta))
			reverse_drift = maxf(reverse_drift, delta)
			largest_step = maxf(largest_step, absf(delta))
			landings += int(step < previous_phase[leg])
			previous_phase[leg] = step
			previous_x[leg] = world_x
		_check(on_ground, kind + " lost all support during its stride")
	print("%s: support drift %.0f px, reverse drift %.0f px, largest step at 240 Hz %.0f px" %
		[kind, planted_drift, reverse_drift, largest_step])
	_check(lift_samples > 0 and landings >= legs, kind + " did not complete a stride")
	_check(planted_drift == 0.0, kind + " slid on its supporting foot")
	_check(reverse_drift == 0.0, kind + " swung a foot backwards")
	# The swing covers one stride with the peak slope of smoothstep (1.5).
	var continuous_limit := 1.5 * speed * SAMPLE / (1.0 - gait.support)
	_check(largest_step <= gait.pixel + continuous_limit, kind + " jumped between poses")


func _check_stop(kind: String) -> void:
	var art := Art.new()
	var profile := Gait.new(kind, 0.0, 0.0)
	# End a partial movement tick with the first foot halfway through its swing.
	var x := (15.0 - (profile.support + 1.0) * 0.5) * profile.stride
	# The hound's first leg enters the cycle ahead of the others.
	x += profile.leg_phase(0) * profile.stride
	art._enemy_gait(kind, 1, x + 0.75, true)
	art._arena_time = Run.STEP
	var moving_pose := Gait.new(kind, x, art._arena_time)
	var gait := art._enemy_gait(kind, 1, x, false)
	var lifted := gait.foot(0)
	_check(lifted == moving_pose.foot(0) and lifted.y < 0, kind + " snapped at the stop tick")
	var previous_y := lifted.y
	for frame in range(1, 48):
		art._arena_time = (1 + frame) * Run.STEP
		gait = art._enemy_gait(kind, 1, x, false)
		var foot := gait.foot(0)
		_check(foot.x == lifted.x and foot.y >= previous_y and foot.y <= 0,
			kind + " slid or bounced while settling")
		_check(foot.y - previous_y <= 1, kind + " dropped its foot abruptly")
		previous_y = foot.y
	_check(previous_y == 0 and gait.weight == 0.0, kind + " did not settle on the ground")
	gait = art._enemy_gait(kind, 1, x, true)
	_check(gait.foot(0) == Vector2i(lifted.x, 0), kind + " snapped when starting again")


func _check_knee() -> void:
	var hip := Vector2i(2, -13)
	var ankle := Vector2i(-4, -4)
	var middle := (hip + ankle) / 2
	_check(Gait.knee(hip, ankle, 0).x < middle.x, "The knee must point forward")
	_check(Gait.knee(hip, ankle, 5).x < Gait.knee(hip, ankle, 0).x,
		"The knee must bend farther forward as the foot rises")


func _world_x(gait: Gait, leg: int, x: float) -> float:
	return snappedf(x, gait.pixel) + gait.foot(leg).x * gait.pixel


func _check(ok: bool, message: String) -> void:
	if not ok:
		failed = true
		push_error(message)
