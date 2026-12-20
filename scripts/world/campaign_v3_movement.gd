extends RefCounted
## Per-instance path cursor: returns desired velocity only, never teleports
## or owns collision. The host must use its normal swept movement pipeline.
const Rules = preload("res://scripts/world/campaign_v3_rules.gd")
const DT := 1.0 / 60.0
var _path: Dictionary
var _anchor: Vector2
var _index := 0
var _entered_tick := -1
var _waypoint_reached := -1
var _step_origin := Vector2.ZERO
var _charge_start := Vector2.ZERO
var _side := 1.0
var _phase_offset := 0
var _last_tick := -1
var _start_tick := -1
var _start_delay_ticks := 0
var finished := false
var single_forward := false
var _base_mult:=1.0
var _forward_mult:=1.0
var fault := ""

func configure(path: Dictionary, anchor: Vector2, side: float = 1.0, phase_offset_s: float = 0.0) -> void:
	_path = path
	single_forward=not path.loop and path.steps.size()==1 and path.steps[0].op=="advance" and path.steps[0].until.op=="at_front_limit" and not path.steps[0].has("duration_s")
	_base_mult=float(path.base_mult)
	_forward_mult=float(path.steps[0].speed_mult) if single_forward else 1.0
	_anchor = anchor
	_index = 0
	_entered_tick = -1
	_waypoint_reached = -1
	_side = -1.0 if side < 0.0 else 1.0
	_phase_offset = Rules.ticks(phase_offset_s)
	_last_tick = -1
	_start_tick = -1
	_start_delay_ticks = Rules.ticks(path.get("start_delay_s",0.0))
	finished = false
	fault = ""

func _next(position: Vector2) -> void:
	_index += 1
	_entered_tick = -1
	_waypoint_reached = -1
	if _index == _path.steps.size():
		if _path.loop:
			_index = 0
			if _path.get("loop_anchor","initial")=="current":
				_anchor=position
		else:
			finished = true

func velocity(tick: int, source: Dictionary, units: Array, context: Dictionary, stage_speed: float,
		squad_speed_mult: float, personal_cap: float, individual: bool = false) -> Vector2:
	if finished or not fault.is_empty():
		return Vector2.ZERO
	if tick < _last_tick:
		fault = "movement tick moved backwards"
		return Vector2.ZERO
	_last_tick = tick
	if source.get("stopped", false):
		# Host advances an effective movement clock only while allowed to move.
		return Vector2.ZERO
	if _start_delay_ticks>0 and not _start_delay_finished(tick):
		return Vector2.ZERO
	var speed := personal_cap if individual else stage_speed * squad_speed_mult
	speed *= float(_path.base_mult)
	var position: Vector2 = source.position
	if single_forward:
		if source.get("at_front_limit",false):
			_next(position)
			return Vector2.ZERO
		return Vector2.DOWN*minf(speed*float(_path.steps[0].speed_mult),personal_cap)
	for _iteration in _path.steps.size() + 1:
		if finished:
			return Vector2.ZERO
		var step: Dictionary = _path.steps[_index]
		if _entered_tick < 0:
			_entered_tick = tick
			_charge_start = position
			_step_origin = position
		var elapsed := tick - _entered_tick
		var cap := minf(speed * float(step.get("speed_mult", 1.0)), personal_cap)
		match step.op:
			"advance":
				if (step.has("duration_s") and elapsed >= Rules.ticks(step.duration_s)) or Rules.condition(step.until, source, units, context):
					_next(position)
					continue
				return Vector2.DOWN * cap
			"hold":
				if step.duration_s != null and elapsed >= Rules.ticks(step.duration_s):
					_next(position)
					continue
				return Vector2.ZERO
			"waypoint":
				var offset := Vector2(float(step.offset_cells[0]) * _side, float(step.offset_cells[1])) * 32.0
				var target := _anchor + offset
				var axis:String = step.get("axis","both")
				if axis=="x":target.y=position.y
				elif axis=="y":target.x=position.x
				# Optional timed waypoint: the intended duration determines
				# requested speed, but collisions and the personal cap still
				# determine actual arrival. Off-axis drift never teleports.
				var drift:=Vector2.DOWN*minf(personal_cap,speed*float(step.get("drift_y_mult",0.0)))
				if target.distance_to(position) <= 0.001:
					if _waypoint_reached < 0:
						_waypoint_reached = tick
					if tick - _waypoint_reached >= Rules.ticks(step.hold_s):
						_next(position)
						continue
					return drift
				_waypoint_reached = -1
				if step.has("travel_s"):
					var start:=_step_origin
					if axis=="x":start.y=target.y
					elif axis=="y":start.x=target.x
					cap=minf(personal_cap,start.distance_to(target)/float(step.travel_s))
				return (_towards(position,target,cap)+drift).limit_length(personal_cap)
			"ping_pong":
				var period := maxi(1, Rules.ticks(step.period_s))
				if elapsed >= period * int(step.cycles):
					_next(position)
					continue
				var wave := _wave(step,float(elapsed + _phase_offset) / float(period))
				var axis := Vector2.RIGHT * _side if step.axis == "x" else Vector2.DOWN
				var target := _anchor + axis * wave * float(step.amplitude_px)
				return _towards(position, target, cap)
			"follow_allies":
				var selected := Rules.select(step.selector, source, units, context)
				if selected.is_empty():
					return Vector2.ZERO
				var centroid := Vector2.ZERO
				for ally: Dictionary in selected:
					centroid += ally.position
				centroid /= selected.size()
				var offset := Vector2(step.desired_offset_px[0], step.desired_offset_px[1])
				return _towards(position, centroid + offset, minf(personal_cap, speed * float(step.max_speed_mult)))
			"charge":
				var warn := Rules.ticks(step.warning_s)
				var duration := maxi(1, Rules.ticks(step.duration_s))
				var recovery := Rules.ticks(step.recover_s)
				var back := Rules.ticks(step.get("return_s", 0.0))
				var cycle := maxi(1, warn + duration + recovery + back)
				if elapsed >= cycle * int(step.get("repeat_count", 1)):
					_next(position)
					continue
				var local := elapsed % cycle
				if local < warn:
					return Vector2.ZERO
				if local < warn + duration:
					return Vector2.DOWN * float(step.distance_px) / (duration * DT)
				if local < warn + duration + back:
					return _towards(position, _charge_start, float(step.distance_px) / (back * DT))
				return Vector2.ZERO
		fault = "unknown movement op: " + str(step.op)
		return Vector2.ZERO
	fault = "movement loop had no positive-duration step"
	return Vector2.ZERO

func _start_delay_finished(tick:int)->bool:
	if _start_tick<0:
		_start_tick=tick
	return tick-_start_tick>=_start_delay_ticks

static func _towards(position: Vector2, target: Vector2, speed: float) -> Vector2:
	return (target - position).limit_length(maxf(speed, 0.0) * DT) / DT


static func _wave(step: Dictionary, cycle_fraction: float) -> float:
	var angle:=TAU*cycle_fraction
	return 0.5*(1.0-cos(angle)) if step.get("waveform","sine")=="out_and_back" else sin(angle)

## A single looping oscillation can be anchored to a moving body instead
## of its spawn point. This is independent of boss or guard identity.
func relative_oscillation(age: int) -> Dictionary:
	if not _path.loop or _path.steps.size()!=1 or _path.steps[0].op!="ping_pong":
		return {}
	var step: Dictionary=_path.steps[0]
	var period:=maxi(1,Rules.ticks(step.period_s))
	if age<_start_delay_ticks:return {"offset":Vector2.ZERO,"returned":false}
	var local: int=posmod(age-_start_delay_ticks+_phase_offset,period)
	var axis:=Vector2.RIGHT*_side if step.axis=="x" else Vector2.DOWN
	return {"offset":axis*_wave(step,float(local)/float(period))*float(step.amplitude_px),"returned":local==0}


func forward_velocity(tick:int,source:Dictionary,stage_speed:float,squad_speed_mult:float,personal_cap:float,individual:bool)->Vector2:
	if finished or not fault.is_empty():
		return Vector2.ZERO
	if tick<_last_tick:
		fault="movement tick moved backwards"
		return Vector2.ZERO
	_last_tick=tick
	if source.get("stopped",false):
		return Vector2.ZERO
	if _start_delay_ticks>0 and not _start_delay_finished(tick):
		return Vector2.ZERO
	if source.get("at_front_limit",false):
		_next(source.position)
		return Vector2.ZERO
	var speed:=personal_cap if individual else stage_speed*squad_speed_mult
	speed*=_base_mult
	return Vector2.DOWN*minf(speed*_forward_mult,personal_cap)


## Expose a path charge warning through the same renderer contract as an
## ability dash. The effective movement clock pauses during stop.
func charge_warning(tick:int)->bool:
	if finished or _entered_tick<0 or _index>=_path.steps.size():
		return false
	var step:Dictionary=_path.steps[_index]
	if step.op!="charge":return false
	var warn:=Rules.ticks(step.warning_s)
	var duration:=maxi(1,Rules.ticks(step.duration_s))
	var cycle:=maxi(1,warn+duration+Rules.ticks(step.recover_s)+Rules.ticks(step.get("return_s",0.0)))
	return posmod(tick-_entered_tick,cycle)<warn
