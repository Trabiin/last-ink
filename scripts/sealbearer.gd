class_name SealBearer
extends Enemy
## Seal-Bearer (issue #31, Chapter 5): a porter of the Office of Seals carrying one of the Great Seals of the Concord, a
## disc of brass and wax as wide as a cartwheel. It stamps things approved, and it has decided you are a thing.
## Pattern: plods after its target. In reach it heaves the seal over its head (HEAVE_TIME: a ring on the floor marks the
## spot, following the target for the first half and then fixed), lurches onto the spot and stamps: everyone in the
## ring is hit, and the stamp leaves a pool of hot wax (WaxPool, WAX_TIME) that slows anyone who wades through it. The
## bearer is then stuck prising the seal out of the floor (STUCK_TIME), taking STUCK_MULT. Hits while it heaves do not
## stop it. Get out of the ring, keep out of the wax, and hit it while it struggles.

const REACH := 78.0
const HEAVE_TIME := 1.0
const LURCH := 56.0  # the furthest it lurches onto the spot
const STAMP_R := 30.0
const WAX_R := 30.0
const WAX_TIME := 4.0
const WAX_SLOW := 0.5
const STUCK_TIME := 1.4
const STUCK_MULT := 1.4
const STAMP_EVERY := 3.2
const WAX := Color("a8302a")
const BRASS := Color("c9a54a")

enum { S_HEAVE = 10, S_STUCK = 11 }

var damage := 13
var stamp_cd := 1.4
var stamp_at := Vector2.ZERO
var noticed := false
var ring_mark: FloorMark = null


func _ready() -> void:
	art_id = "sealbearer"
	super._ready()
	stamp_cd = 1.0 + randf_range(0.0, 1.0)


func _physics_process(delta: float) -> void:
	if dying_t >= 0.0:
		return
	delta *= Assists.pace()  # enemy speed assist (issue #192)
	anim_t += delta
	flash_t = maxf(flash_t - delta, 0.0)
	state_t -= delta
	stamp_cd -= delta
	taunt_t = maxf(taunt_t - delta, 0.0)
	var dir := Vector2.ZERO
	if target == null or target.dead or target.global_position.distance_to(global_position) > LOSE:
		target = _find_target(AGGRO)
	if target and not noticed:
		noticed = true
		EnemyKinds.notice(self)
	match state:
		S_HEAVE:
			if target and not target.dead and state_t > HEAVE_TIME * 0.5:  # it fixes the spot halfway up
				stamp_at = _clamp_lurch(target.global_position)
			if ring_mark != null and is_instance_valid(ring_mark):
				ring_mark.global_position = stamp_at
			facing = (stamp_at - global_position).normalized() if stamp_at.distance_to(global_position) > 1.0 else facing
			if state_t <= 0.0:
				_stamp()
		S_STUCK:
			if state_t <= 0.0:
				_set_state(State.CHASE, 0.0)
		State.STAGGER, State.RECOVER:
			if state_t <= 0.0:
				_set_state(State.CHASE, 0.0)
		_:
			var tgt: Node2D = target
			if tgt == null and goal != null and is_instance_valid(goal):
				tgt = goal
			if tgt == null:
				if state_t <= 0.0:
					state_t = randf_range(1.0, 2.2)
					wander_dir = Vector2.ZERO if randf() < 0.4 else Vector2.RIGHT.rotated(randf() * TAU)
					if global_position.distance_to(home) > 90.0:
						wander_dir = (home - global_position).normalized()
				dir = wander_dir * 0.5
			else:
				var to := tgt.global_position - global_position
				facing = to.normalized()
				if to.length() > REACH * 0.6:
					dir = facing
				if to.length() <= REACH and stamp_cd <= 0.0 and stun_left() <= 0.0:
					stamp_cd = STAMP_EVERY + randf_range(-0.3, 0.5)
					stamp_at = _clamp_lurch(tgt.global_position)
					_set_state(S_HEAVE, HEAVE_TIME)
					_put_mark()
					Audio.sfx("cast", 0.5, -6.0, tr("A seal-bearer heaves the Great Seal up"))
	velocity = dir * move_speed + knockback
	knockback = knockback.move_toward(Vector2.ZERO, 800.0 * delta)
	if state == S_HEAVE or state == S_STUCK:
		velocity = Vector2.ZERO
	_slide()
	queue_redraw()


func _clamp_lurch(p: Vector2) -> Vector2:
	var to := p - global_position
	return global_position + to.limit_length(LURCH)


func _put_mark() -> void:
	_drop_mark()
	ring_mark = FloorMark.put(self, _paint_mark)
	ring_mark.global_position = stamp_at


func _drop_mark() -> void:
	if ring_mark != null and is_instance_valid(ring_mark):
		ring_mark.queue_free()
	ring_mark = null


func _paint_mark(ci: CanvasItem) -> void:
	if state != S_HEAVE:
		return
	var k := clampf(1.0 - state_t / HEAVE_TIME, 0.0, 1.0)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.6))
	Telegraph.circle(ci, Vector2.ZERO, STAMP_R, k)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## It lurches onto the spot and stamps: everyone in the ring is hit, and the wax stays.
func _stamp() -> void:
	_drop_mark()
	var free := move_and_collide(stamp_at - global_position, true)  # it stops at a wall
	if free == null:
		global_position = stamp_at
	else:
		global_position += (stamp_at - global_position) * 0.5
		stamp_at = global_position
	for n in get_tree().get_nodes_in_group("heroes"):
		var h := n as Hero
		if h == null or h.dead or h.global_position.distance_to(stamp_at) > STAMP_R + h.radius:
			continue
		if h.take_hit(Empire.damage_to_party(roundi(damage * hit_mult())), stamp_at, 200.0):
			Status.struck(self, h)
	if goal != null and is_instance_valid(goal) and goal.global_position.distance_to(stamp_at) <= STAMP_R + 8.0:
		goal.nibble(damage)
	var pool := WaxPool.new()
	pool.r = WAX_R
	pool.life = WAX_TIME
	pool.slow = WAX_SLOW
	var scene := get_tree().current_scene
	var floor_node: Node = scene.get("area") if scene != null and scene.get("area") != null else get_parent()
	floor_node.add_child(pool)
	pool.global_position = stamp_at
	Fx.ring(get_parent(), stamp_at, STAMP_R, WAX)
	Fx.burst(get_parent(), stamp_at + Vector2(0, -4), [WAX, BRASS, Color("e8d0a0")], 16, 100.0)
	Audio.sfx("heavy", 0.7, -2.0, tr("The Great Seal stamps down"))
	if scene != null and scene.has_method("shake"):
		scene.shake(2.5)
	_set_state(S_STUCK, STUCK_TIME)


func heaving() -> bool:
	return state == S_HEAVE and dying_t < 0.0


func stuck() -> bool:
	return state == S_STUCK and dying_t < 0.0


func lunge_damage() -> int:
	return damage


func _adjust_damage(amount: int) -> int:
	amount = super._adjust_damage(amount)
	return roundi(amount * STUCK_MULT) if state == S_STUCK else amount


func _on_hit() -> void:
	if state == S_HEAVE or state == S_STUCK:
		return  # the seal is coming down whatever you do
	_set_state(State.STAGGER, 0.25)


func _on_death() -> void:
	_drop_mark()
	super._on_death()


func _exit_tree() -> void:
	_drop_mark()


# ---------------------------------------------------------------- drawing

func _process(delta: float) -> void:
	if art == null or dying_t >= 0.0 or not (state in [S_HEAVE, S_STUCK]):
		if sprite != null:
			sprite.scale = Vector2.ONE
		super._process(delta)
		return
	var row := Hero.dir_row(facing)
	var key := "attack" if art.has("attack") else "idle"
	var n := art.frames_of(key)
	if state == S_HEAVE:
		var k := clampf(1.0 - state_t / HEAVE_TIME, 0.0, 0.999)
		art.apply_frame(sprite, key, row, mini(int(k * float(n) * 0.5), n - 1))
		sprite.scale = Vector2(1.0 - 0.06 * k, 1.0 + 0.1 * k)
		sprite.position = Vector2(randf_range(-0.6, 0.6), 0)
	else:
		art.apply_frame(sprite, key, row, n - 1)
		sprite.scale = Vector2.ONE
		sprite.position = Vector2(sin(anim_t * 26.0) * 0.8, 1)
	queue_redraw()
	overlay.queue_redraw()


func _draw() -> void:
	if dying_t < 0.0:
		draw_shadow(8.0)
	if art == null and dying_t < 0.0:
		draw_rect(Rect2(-6, -20, 12, 18), c(Color("5a3a3a")))
		draw_circle(Vector2(0, -24), 6.0, c(BRASS))


func _draw_overlay() -> void:
	super._draw_overlay()
	if dying_t >= 0.0:
		return
	if state == S_HEAVE:
		Telegraph.alert(overlay, Vector2(-2, -34), 10)
	elif state == S_STUCK:  # wax smoke: it is open
		for i in 3:
			var a := anim_t * 4.0 + TAU * i / 3.0
			overlay.draw_circle(Vector2(cos(a) * 8.0, -6.0 + sin(a) * 2.0), 1.2, Color(WAX, 0.9))


## The hot wax a stamp leaves on the floor: anyone standing in it wades at `slow` of their speed (Hero.mire_t), until it
## sets and is gone. Lives on the Area under the entities, like StruckLine.
class WaxPool extends Node2D:
	var r := 30.0
	var life := 4.0
	var slow := 0.5
	var t := 0.0

	func _physics_process(delta: float) -> void:
		t += delta
		if t >= life:
			queue_free()
			return
		var gentle := 0.6 if Assists.gentle_blank() else 1.0
		for n in get_tree().get_nodes_in_group("heroes"):
			var h := n as Hero
			if h == null or h.dead:
				continue
			var d := h.global_position - global_position
			if Vector2(d.x, d.y / 0.6).length() <= r + h.radius:
				h.mire_mult = minf(h.mire_mult, slow) if h.mire_t > 0.0 else slow
				h.mire_t = maxf(h.mire_t, 0.25 * gentle)
		queue_redraw()

	func covers(p: Vector2) -> bool:
		var d := p - global_position
		return Vector2(d.x, d.y / 0.6).length() <= r

	func _draw() -> void:
		var fade := clampf((life - t) / 0.8, 0.0, 1.0)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.6))
		draw_circle(Vector2.ZERO, r, Color(SealBearer.WAX, 0.45 * fade))
		draw_arc(Vector2.ZERO, r, 0, TAU, 28, Color(Color("e8d0a0"), 0.6 * fade), 1.5)
		draw_arc(Vector2.ZERO, r * 0.55, 0, TAU, 20, Color(SealBearer.BRASS, 0.5 * fade), 1.0)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
