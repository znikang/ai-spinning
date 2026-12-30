extends RefCounted
## Fixed-step, host-authoritative simulation shared by both mobile platforms.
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

func reset(selected_arena: int = 0) -> void:
	arena = clampi(selected_arena, 0, 2)
	phase = "ready"
	tops.clear()
	cooldowns = [0.0, 0.0, 0.0]
	winner = -2
	hits = 0
	elapsed = 0.0

func launch(powers: Array, kinds: Array) -> void:
	reset(arena)
	for i in range(2):
		var power: float = clampf(float(powers[i]), -50.0, 50.0)
		var side: float = 1.0 if i == 0 else -1.0
		tops.append({"p":Vector2(-0.64 * side, 0), "v":Vector2(0.5 * side, signf(power) * 1.1 * side),
			"w":absf(power), "dir":signf(power), "kind":clampi(int(kinds[i]), 0, 3),
			"angle":0.0, "air":0.0, "rail":0.0, "out":false})
	phase = "drop"

func step(dt: float) -> void:
	if phase not in ["drop", "fight"]:
		return
	elapsed += dt
	if phase == "drop":
		for o in tops:
			o.angle += o.dir * o.w * dt * 2.0
		if elapsed >= 0.6:
			phase = "fight"
		return
	for i in range(3):
		cooldowns[i] = maxf(0.0, cooldowns[i] - dt)
	for o in tops:
		move_top(o, dt)
	collide()
	for i in range(2):
		pads(tops[i], tops[1-i])
	var a: bool = tops[0].out or tops[0].w <= 0.0
	var b: bool = tops[1].out or tops[1].w <= 0.0
	if a or b:
		phase = "done"
		winner = -1 if a and b else (1 if a else 0)

func move_top(o: Dictionary, dt: float) -> void:
	var spec: Dictionary = TYPES[o.kind]
	var bowl: Dictionary = ARENAS[arena]
	var r: float = maxf(o.p.length(), 0.001)
	var n: Vector2 = o.p / r
	var spin: float = minf(o.w / 25.0, 1.0)
	var e: float = r / 1.2
	var slope: float = (2.5 * e + 4.0 * e * e * e) * bowl.slope
	var drive: float = o.dir * spin * 1.5 * spec.drive * minf(r * 3.0, 1.0)
	o.v += (-n * slope + Vector2(-n.y, n.x) * drive - o.v * (0.18 + (1.0-spin)*1.2)) * dt
	o.p += o.v * dt
	o.w = maxf(0.0, o.w - dt * (0.7 + o.w * 0.04) * spec.decay)
	o.angle += o.dir * o.w * dt * 2.0
	o.air = maxf(0.0, o.air - dt)
	o.rail = maxf(0.0, o.rail - dt)
	r = o.p.length()
	if bowl.rail and o.rail <= 0.0 and o.w > 12.0 and absf(r - 0.78) < 0.035:
		o.rail = 2.0
		o.v += Vector2(-o.p.y, o.p.x).normalized() * o.dir * 1.3
		o.w -= 0.8
	if r > 1.03:
		n = o.p.normalized()
		var vn: float = o.v.dot(n)
		if vn > bowl.out and o.air <= 0.0:
			o.out = true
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
	var impulse: float = vn*0.92 + minf(absf(slip),2.0)*0.18 + minf(0.6,0.25+(a.w+b.w)*0.012)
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

func snapshot() -> Dictionary:
	# Only primitives cross the network; never deserialize arbitrary Objects.
	var values: Array = []
	for o in tops:
		values.append([o.p.x,o.p.y,o.w,o.angle,o.air,o.kind,o.out])
	return {"phase":phase,"arena":arena,"winner":winner,"tops":values,"pads":cooldowns.duplicate(),"elapsed":elapsed}
