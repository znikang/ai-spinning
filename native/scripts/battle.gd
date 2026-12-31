extends RefCounted
## Host-authoritative Web rules: a fixed 60 Hz gameplay frame, six 360 Hz substeps.
## Keeping the Web frame boundary also preserves its 70 ms impact pause and pad order.
const FRAME: float = 1.0/60.0
const SUBSTEPS: int = 6
const TYPES = [
	{"name":"平衡型", "attack":1.0, "mass":1.0, "decay":1.0, "drive":1.0},
	{"name":"攻擊型", "attack":1.35, "mass":0.95, "decay":1.3, "drive":1.6},
	{"name":"防禦型", "attack":0.9, "mass":1.4, "decay":1.05, "drive":0.6},
	{"name":"持久型", "attack":0.8, "mass":0.95, "decay":0.65, "drive":0.7}]
const ARENAS = [
	{"name":"標準盤", "slope":1.0, "out":2.1, "height":0.32, "rail":true},
	{"name":"深碗", "slope":1.8, "out":2.8, "height":0.65, "rail":true},
	{"name":"平盤", "slope":0.4, "out":1.5, "height":0.06, "rail":false}]
var arena: int = 0
var phase: String = "ready"
var tops: Array = []
var cooldowns: Array = [0.0, 0.0, 0.0]
var winner: int = -2
var hits: int = 0
var elapsed: float = 0.0
var accumulator: float = 0.0
var hit_stop: float = 0.0
var impact_serial: int = 0
var impact_strength: float = 0.0
var rng := RandomNumberGenerator.new()

func _init() -> void:
	rng.randomize()

func reset(selected_arena: int = 0) -> void:
	arena = clampi(selected_arena, 0, 2)
	phase = "ready"
	tops.clear()
	cooldowns = [0.0, 0.0, 0.0]
	winner = -2
	hits = 0
	elapsed = 0.0
	accumulator = 0.0
	hit_stop = 0.0
	impact_serial = 0
	impact_strength = 0.0

func launch(powers: Array, kinds: Array) -> void:
	reset(arena)
	for i in range(2):
		var power: float = clampf(float(powers[i]), -50.0, 50.0)
		var side: float = 1.0 if i == 0 else -1.0
		tops.append({"p":Vector2(-0.66 if i==0 else 0.62, 0), "v":Vector2(0.5 * side, signf(power) * 1.1 * side),
			"w":absf(power), "dir":signf(power), "kind":clampi(int(kinds[i]), 0, 3),
			"angle":0.0, "air":0.0, "rail":0.0, "out":false, "fall_time":0.0})
	phase = "drop"

func step(dt: float) -> void:
	if phase == "ready" or not is_finite(dt) or dt <= 0.0:
		return
	accumulator += dt
	while accumulator+0.000000001 >= FRAME:
		accumulator = maxf(0.0,accumulator-FRAME)
		advance_frame()

func advance_frame() -> void:
	elapsed += FRAME
	if phase == "drop":
		for o in tops:
			o.angle += o.dir*o.w*FRAME*2.0
		if elapsed+0.000000001 >= 0.6:
			phase = "fight"
			impact(0.4)
	if phase == "fight":
		if hit_stop > 0.0:
			hit_stop -= FRAME
		else:
			for substep in range(SUBSTEPS):
				move_top(tops[0],FRAME/SUBSTEPS)
				move_top(tops[1],FRAME/SUBSTEPS)
				pads(tops[0],tops[1])
				pads(tops[1],tops[0])
				collide()
				var a: bool = tops[0].out or tops[0].w <= 0.0
				var b: bool = tops[1].out or tops[1].w <= 0.0
				if a or b:
					phase = "done"
					winner = -1 if a and b else (1 if a else 0)
					break
	elif phase == "done":
		# Web keeps the winner spinning and lets the losing top fall outside the bowl.
		for o in tops:
			move_top(o,FRAME)
	for i in range(3):
		cooldowns[i] = maxf(0.0,cooldowns[i]-FRAME)

func impact(strength: float) -> void:
	impact_serial += 1
	impact_strength = strength
	if strength > 1.2:
		hit_stop = 0.07

func move_top(o: Dictionary, dt: float) -> void:
	if o.out:
		o.fall_time += dt
		o.p += o.v*dt
		if o.p.length()>1.55:
			o.p = o.p.normalized()*1.55
			o.v = Vector2.ZERO
		if o.fall_time>0.7:
			o.v = Vector2.ZERO
		o.w = maxf(0.0,o.w-dt*10.0)
		o.angle += o.dir*o.w*dt*2.0
		return
	var spec: Dictionary = TYPES[o.kind]
	var bowl: Dictionary = ARENAS[arena]
	var r: float = o.p.length()
	if r==0.0:
		r = 0.001
	var n: Vector2 = o.p / r
	var spin: float = minf(o.w / 25.0, 1.0)
	var e: float = r / 1.2
	var slope: float = (2.5 * e + 4.0 * e * e * e) * bowl.slope
	var drive: float = o.dir * spin * 1.5 * spec.drive * minf(r * 3.0, 1.0)
	o.v += (-n * slope + Vector2(-n.y, n.x) * drive - o.v * (0.18 + (1.0-spin)*1.2)) * dt
	o.p += o.v * dt
	o.w = maxf(0.0, o.w - dt * (0.7 + o.w * 0.04) * spec.decay)
	o.angle += o.dir * o.w * dt * 2.0
	if o.w<=0.0:
		o.v = Vector2.ZERO
	o.air = maxf(0.0, o.air - dt)
	o.rail = maxf(0.0, o.rail - dt)
	r = o.p.length()
	if bowl.rail and o.rail <= 0.0 and o.w > 12.0 and absf(r - 0.78) < 0.035:
		o.rail = 2.0
		o.v += Vector2(-o.p.y, o.p.x).normalized() * o.dir * 1.3
		o.w -= 0.8
		impact(0.5)
	if r > 1.03:
		n = o.p.normalized()
		var vn: float = o.v.dot(n)
		if vn > bowl.out:
			o.out = true
			o.fall_time = 0.0
			o.v = n*1.3
			o.air = 0.0
			impact(2.0)
			return
		else:
			o.p = n * 1.03
			if vn > 0.0:
				o.v -= 1.6 * vn * n
				o.w = maxf(0.0, o.w - vn * 0.4)

func collide() -> void:
	var a: Dictionary = tops[0]
	var b: Dictionary = tops[1]
	if a.out or b.out or a.air > 0.0 or b.air > 0.0:
		return
	var delta: Vector2 = b.p - a.p
	var d: float = delta.length()
	if d >= 0.39:
		return
	var n: Vector2 = delta / d if d > 0.0001 else Vector2.RIGHT
	var tangent := Vector2(-n.y, n.x)
	var push: float = (0.39-d)*0.5
	a.p -= n*push
	b.p += n*push
	var vn: float = (a.v-b.v).dot(n)
	if vn <= 0.0:
		return
	var slip: float = (a.v-b.v).dot(tangent)+(a.dir*a.w+b.dir*b.w)*0.04
	var impulse: float = vn*0.92 + minf(absf(slip),2.0)*0.18*(0.6+rng.randf()*0.8) + (minf(0.6,0.25+(a.w+b.w)*0.012) if a.w>0.0 or b.w>0.0 else 0.0)
	var friction: float = signf(slip)*minf(absf(slip)*0.25,impulse*0.4)
	var ka: float = TYPES[b.kind].attack / TYPES[a.kind].mass
	var kb: float = TYPES[a.kind].attack / TYPES[b.kind].mass
	a.v -= (n*impulse+tangent*friction)*ka
	b.v += (n*impulse+tangent*friction)*kb
	var aw: float = a.w
	var bw: float = b.w
	a.w = maxf(0.0,aw-impulse*0.5*(0.6+bw/(aw+bw+1.0))*ka)
	b.w = maxf(0.0,bw-impulse*0.5*(0.6+aw/(aw+bw+1.0))*kb)
	hits += 1
	impact(impulse)

func pads(o: Dictionary, foe: Dictionary) -> void:
	if o.out or o.w <= 0.0 or o.air > 0.0:
		return
	for i in range(3):
		var p := Vector2.from_angle(-PI/2.0+i*TAU/3.0)*0.5
		if cooldowns[i] > 0.0 or o.p.distance_to(p) > 0.19:
			continue
		cooldowns[i] = 4.0
		if i == 0:
			o.w = minf(50.0,o.w+8.0)
			o.v *= 1.8
		elif i == 1:
			o.air = 0.6
			o.v = (foe.p-o.p).normalized()*1.6
		else:
			var amount: float = minf(5.0,foe.w)
			foe.w -= amount
			o.w = minf(50.0,o.w+amount)
		impact(1.3)

func snapshot() -> Dictionary:
	# Only primitives cross the network; never deserialize arbitrary Objects.
	var values: Array = []
	for o in tops:
		values.append([o.p.x,o.p.y,o.w,o.angle,o.air,o.kind,o.out,o.v.x,o.v.y,o.fall_time,o.dir])
	return {"phase":phase,"arena":arena,"winner":winner,"tops":values,"pads":cooldowns.duplicate(),"elapsed":elapsed,"impact":[impact_serial,impact_strength],"paused":phase=="fight" and hit_stop>0.0}
