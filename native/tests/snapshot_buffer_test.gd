extends SceneTree
const Buffer = preload("res://scripts/snapshot_buffer.gd")
var failures: int = 0

func check(condition: bool, text: String) -> void:
	if not condition:
		failures += 1
		push_error(text)

func state(sequence: int, time: float, x: float, angle: float, phase: String = "fight", round_id: int = 1) -> Dictionary:
	return {"sequence":sequence,"server_time":time,"round":round_id,"phase":phase,"arena":0,"winner":-2,
		"elapsed":time,"pads":[0.0,0.0,0.0],"tops":[[x,0.0,30.0,angle,0.0,0,false,1.0,0.0],[-x,0.3,28.0,-angle,0.0,1,false,-1.0,0.0]]}

func _initialize() -> void:
	var buffer = Buffer.new()
	var first := state(1,0.0,0.0,0.0)
	var second := state(2,0.05,0.05,5.0)
	check(buffer.push(first,1000.0),"First packet accepted with unrelated client clock")
	check(buffer.push(second,1000.05),"Second packet accepted")
	var middle: Dictionary = buffer.sample(1000.025+Buffer.DELAY)
	check(absf(float(middle.tops[0][0])-0.025)<0.0001,"Position interpolates between packets")
	check(absf(float(middle.tops[0][3])-2.5)<0.0001,"Fast spin interpolates unwrapped instead of reversing")
	check(first.tops[0][0]==0.0 and second.tops[0][0]==0.05,"Sampling must not mutate network state")
	check(not buffer.push(first,1000.07),"Reordered packet rejected")
	var predicted: Dictionary = buffer.sample(1001.0)
	check(absf(float(predicted.tops[0][0])-0.1)<0.0001,"Prediction stops after 50 ms")
	check(buffer.sample(1005.0).tops[0][0]==predicted.tops[0][0],"Outage cannot drift indefinitely")
	buffer.clear(2)
	check(not buffer.push(state(3,1.0,0.2,3.0,"fight",1),1001.0),"Prior-round packet cannot revive a reset battle")
	check(buffer.push(state(4,1.1,0.2,3.0,"fight",2),1001.1),"Current round accepted")
	var terminal := state(5,1.2,0.2,3.0,"done",2)
	terminal.winner = 1
	buffer.push(terminal,1001.2)
	check(buffer.sample(1001.2).winner==1 and buffer.sample(1001.2).phase=="done","Authoritative result is never interpolated away")
	# A pause must not extrapolate stored pre-impact velocity through hit stop.
	var pause_buffer = Buffer.new()
	pause_buffer.push(state(1,0.0,0.0,0.0),10.0)
	var paused := state(2,0.05,0.05,2.0)
	paused["paused"] = true
	pause_buffer.push(paused,10.05)
	check(pause_buffer.sample(11.0).tops[0][0]==0.05,"Hit stop cannot create speculative guest motion")
	# Terminal results arrive immediately; subsequent falling motion still interpolates.
	var falling = Buffer.new()
	var fall_a := state(1,0.0,1.0,1.0,"done")
	fall_a.tops[0].append_array([0.0,1.0])
	fall_a.tops[1].append_array([0.0,1.0])
	fall_a.winner = 1
	falling.push(fall_a,10.0)
	var fall_b: Dictionary = fall_a.duplicate(true)
	fall_b.sequence = 2
	fall_b.server_time = 0.05
	fall_b.tops[0][0] = 1.05
	fall_b.tops[0][9] = 0.05
	falling.push(fall_b,10.05)
	var fall_middle: Dictionary = falling.sample(10.025+Buffer.DELAY)
	check(absf(float(fall_middle.tops[0][9])-0.025)<0.0001,"Guest fall clock interpolates after the result")
	check(absf(float(fall_middle.tops[0][0])-1.025)<0.0001 and fall_middle.winner==1,"Result remains visible during smooth fall")
	var invalid := state(6,1.3,NAN,3.0)
	check(not buffer.push(invalid,1001.3),"Non-finite state rejected")
	check(var_to_bytes(second).size()<1200,"Snapshots remain under normal UDP MTU budget")
	# Replay 30 Hz packets with arrival jitter and one packet lost in every nine.
	buffer.clear()
	var pending: Array = []
	for i in range(61):
		if i%9==4: continue
		var time: float = i/30.0
		var packet := state(i,time,-0.6+0.4*time,100.0*time)
		packet.tops[0][7] = 0.4
		packet.tops[1][7] = -0.4
		pending.append({"at":5.0+time+[0.012,0.0,0.018,0.004][i%4],"data":packet})
	var changes: int = 0
	var previous: float = -INF
	var largest_step: float = 0.0
	for frame in range(241):
		var now: float = 5.0+frame/120.0
		while not pending.is_empty() and pending[0].at<=now:
			var received: Dictionary = pending.pop_front()
			buffer.push(received.data,received.at)
		var rendered: Dictionary = buffer.sample(now)
		if rendered.is_empty(): continue
		var x: float = rendered.tops[0][0]
		if is_finite(previous):
			check(x>=previous-0.00001,"Jitter cannot move constant-velocity motion backwards")
			largest_step = maxf(largest_step,absf(x-previous))
			if absf(x-previous)>0.00001: changes += 1
		previous = x
	check(changes>190,"Rendering must move between packet arrivals at 120 Hz")
	check(largest_step<0.02,"Jitter/loss must not create large positional jumps")
	check(buffer.frames.size()<=Buffer.MAX_FRAMES,"Snapshot history is bounded")
	print("Snapshot smoothing: %d moving render frames, maximum step %.5f, %d failures" % [changes,largest_step,failures])
	quit(1 if failures else 0)
