extends RefCounted
## Local offsets from the landing. Both the projected targets and the mesh
## sample these same points, even after the camera turns.
const BANK := [Vector3(-0.93, 0, -0.93), Vector3(0.29, 0, -1.44), Vector3(1.43, 0, 0.10)]
const LEG := 6
const ARRIVE := 1.12
const GATHER := 1.92
const FINISH := GATHER + 1.60
enum State { READY, STARTED, CLOSING, COMPLETED, CANCELLED }
var state := State.READY
var first := -1
var second := -1
var start := 0.0
var turn := 0.0

func pending() -> bool:
	return state == State.STARTED or state == State.CLOSING

func accepts(left: float) -> bool:
	# Leave room for the return without extending the P5 clock.
	return (state == State.READY and left > ARRIVE + FINISH) or (state == State.STARTED and left > FINISH)

func touch(index: int, now: float) -> void:
	if state == State.READY:
		first = index
		start = now
		state = State.STARTED
	elif state == State.STARTED and index != first:
		second = index
		turn = maxf(now, start + ARRIVE)
		state = State.CLOSING

func cancel() -> void:
	if pending() or state == State.READY:
		state = State.CANCELLED

func advance(now: float, left: float) -> void:
	if state == State.STARTED and not accepts(left):
		cancel()
	elif state == State.CLOSING and now >= turn + FINISH:
		state = State.COMPLETED

func curve(a: Vector3, b: Vector3, t: float, lift: float) -> Vector3:
	var bend := (b - a).cross(Vector3.UP).normalized()
	return a.lerp(b, t) + (Vector3.UP * lift + bend * 0.18) * sin(PI * t)

func sample(i: int, rest: Vector3, now: float) -> Vector3:
	var p := rest
	var rank := i % LEG
	var delay := rank * 0.065
	var reach := 1.0 - rank * 0.145
	if i < LEG:
		var t := smoothstep(delay, delay + 0.78, now - start)
		p = curve(rest.lerp(Vector3.ZERO, t), BANK[first], t * reach, 0.27)
	if state != State.CLOSING:
		return p
	var age := now - turn
	if i >= LEG and i < 2 * LEG:
		# A second ripple follows the first out of the pool, then turns
		# at the chosen bank. Reversing the clicks reverses this arc.
		var t := age - delay
		if t < 0.59:
			p = curve(rest, BANK[first], smoothstep(0.0, 0.59, t), 0.32)
		else:
			p = curve(BANK[first], BANK[second], smoothstep(0.59, 1.46, t) * reach, 0.46)
	if age <= GATHER:
		return p
	var close := smoothstep(GATHER + delay, GATHER + delay + 0.78, age)
	var angle := i * 2.399963 + close * PI
	var swirl := Vector3(cos(angle), 0.0, sin(angle)) * (0.10 + 0.045 * (i % 4))
	var cluster := curve(p, swirl, close, 0.42) + Vector3.UP * close * (i % 4) * 0.055
	return cluster.lerp(rest, smoothstep(GATHER + 1.10, FINISH, age))
