extends RefCounted
## Render between authoritative snapshots; never run independent guest battle physics.
const DELAY: float = 2.0/30.0
const MAX_EXTRAPOLATION: float = 0.05
const MAX_FRAMES: int = 10
var frames: Array = []
var clock_offset: float = 0.0
var clock_ready: bool = false
var last_sequence: int = -1
var last_render_time: float = -INF
var last_arrival: float = 0.0
var last_round: int = -1

func clear(minimum_round: int = -1) -> void:
	frames.clear()
	clock_ready = false
	clock_offset = 0.0
	last_sequence = -1
	last_render_time = -INF
	last_arrival = 0.0
	last_round = minimum_round

func push(snapshot: Dictionary, arrival: float) -> bool:
	if not _valid(snapshot) or not is_finite(arrival):
		return false
	var sequence: int = int(snapshot.get("sequence",last_sequence+1))
	if sequence <= last_sequence:
		return false
	var round_id: int = int(snapshot.get("round",0))
	if round_id < last_round:
		return false
	var timestamp: float = float(snapshot.get("server_time",arrival))
	if not is_finite(timestamp):
		return false
	if not frames.is_empty() and timestamp <= float(frames.back().time):
		return false
	var offset: float = arrival-timestamp
	if not clock_ready:
		clock_offset = offset
		clock_ready = true
	else:
		# Minimum observed transit time prevents packet jitter from shaking the render clock.
		clock_offset = minf(clock_offset,offset)
	if not frames.is_empty():
		var previous: Dictionary = frames.back().state
		if round_id != last_round or snapshot.arena != previous.arena or snapshot.phase == "ready" or (snapshot.phase == "done" and previous.phase != "done") or previous.phase == "ready":
			frames.clear()
			last_render_time = -INF
	last_sequence = sequence
	last_round = round_id
	last_arrival = arrival
	frames.append({"time":timestamp,"state":snapshot.duplicate(true)})
	while frames.size()>MAX_FRAMES:
		frames.pop_front()
	return true

func sample(now: float) -> Dictionary:
	if frames.is_empty():
		return {}
	var latest: Dictionary = frames.back().state
	if latest.phase == "ready" or (latest.phase == "done" and frames.size()==1):
		return latest
	var target: float = maxf(last_render_time,now-clock_offset-DELAY)
	last_render_time = target
	if target <= float(frames[0].time):
		return frames[0].state
	for i in range(1,frames.size()):
		var before: Dictionary = frames[i-1]
		var after: Dictionary = frames[i]
		if target <= float(after.time):
			var ratio: float = clampf((target-before.time)/(after.time-before.time),0.0,1.0)
			return _blend(before.state,after.state,ratio)
	# Bridge one short packet gap, then hold. Never predict an entire missing battle.
	var ahead: float = clampf(target-float(frames.back().time),0.0,MAX_EXTRAPOLATION)
	if latest.phase != "fight" or latest.get("paused",false) or frames.size()<2 or ahead<=0.0:
		return latest
	var before: Dictionary = frames[frames.size()-2]
	var step: float = float(frames.back().time)-float(before.time)
	var result: Dictionary = latest.duplicate()
	var values: Array = []
	for i in range(2):
		var top: Array = latest.tops[i].duplicate()
		var old: Array = before.state.tops[i]
		if not top[6] and float(top[2])>0.0:
			var velocity := Vector2(float(top[0])-float(old[0]),float(top[1])-float(old[1]))/step
			if top.size()>=9:
				velocity = Vector2(top[7],top[8])
			var position := (Vector2(top[0],top[1])+velocity*ahead).limit_length(1.03)
			top[0] = position.x
			top[1] = position.y
			top[3] = float(top[3])+(float(top[3])-float(old[3]))/step*ahead
			top[4] = maxf(0.0,float(top[4])-ahead)
		values.append(top)
	result.tops = values
	return result

func _blend(before: Dictionary, after: Dictionary, weight: float) -> Dictionary:
	var result: Dictionary = before.duplicate()
	result.elapsed = lerpf(float(before.elapsed),float(after.elapsed),weight)
	result.tops = []
	for i in range(2):
		var top: Array = before.tops[i].duplicate()
		var newer: Array = after.tops[i]
		if top[5] != newer[5] or top[6] != newer[6]:
			result.tops.append(newer.duplicate() if weight>=1.0 else top)
			continue
		for field in [0,1,2,3,4]:
			# Angles are unwrapped host angles. lerp_angle would reverse fast-spinning tops.
			top[field] = lerpf(float(top[field]),float(newer[field]),weight)
		if top.size()>9 and newer.size()>9:
			top[9] = lerpf(float(top[9]),float(newer[9]),weight)
		result.tops.append(top)
	result.pads = []
	for i in range(3):
		result.pads.append(lerpf(float(before.pads[i]),float(after.pads[i]),weight))
	if weight>=1.0:
		result.phase = after.phase
		result.winner = after.winner
	return result

func _valid(snapshot: Dictionary) -> bool:
	if snapshot.get("phase") not in ["ready","drop","fight","done"]:
		return false
	if snapshot.get("arena",-1) not in [0,1,2] or not is_finite(float(snapshot.get("elapsed",NAN))):
		return false
	var impact = snapshot.get("impact",[0,0.0])
	if not impact is Array or impact.size()!=2:
		return false
	if not (impact[0] is int or impact[0] is float) or not is_finite(float(impact[0])) or float(impact[0])<0.0:
		return false
	if not (impact[1] is int or impact[1] is float) or not is_finite(float(impact[1])) or float(impact[1])<0.0:
		return false
	var tops = snapshot.get("tops")
	var pads = snapshot.get("pads")
	if not tops is Array or not pads is Array or pads.size()!=3:
		return false
	if tops.size() != (0 if snapshot.phase=="ready" else 2):
		return false
	for top in tops:
		if not top is Array or top.size()<7 or top[5] not in [0,1,2,3]:
			return false
		for i in [0,1,2,3,4]:
			if not (top[i] is float or top[i] is int) or not is_finite(float(top[i])):
				return false
		if top.size()>9 and (not is_finite(float(top[9])) or float(top[9])<0.0):
			return false
		if top.size()>=9 and (not is_finite(float(top[7])) or not is_finite(float(top[8]))):
			return false
	for value in pads:
		if not (value is float or value is int) or not is_finite(float(value)):
			return false
	return true
