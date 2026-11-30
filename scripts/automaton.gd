class_name Automaton
extends Enemy
## Gilt Automaton (issue #31, Chapter 5): a clockwork toll-warden in gold plate, bought by the Office of Tolls when the
## human wardens kept letting their cousins through.
## Pattern: walks up slowly, then either swings its toll-staff (SWING_TIME: a wedge lights up in front of it) or plants its
## feet and spins (SPIN_TIME: a ring lights up round it; everyone inside is hit). Its plating turns most of every blow
## (ARMOUR) and hits never stagger it. After WIND_EVERY attacks its spring runs down: it stands still for WOUND_TIME
## with the key in its back turning, and every blow then lands in full and more (OPEN_MULT). Leave it alone until it
## winds down, then hit it with everything.

const REACH := 36.0  # how close it wants to be before it attacks
const SWING_TIME := 0.7
const SWING_REACH := 42.0
const SWING_HALF := 0.9  # radians either side of the aim
const SPIN_TIME := 0.95
const SPIN_R := 46.0
const RECOVER_TIME := 0.5
const WOUND_TIME := 2.4
const WIND_EVERY := 3
const ARMOUR := 0.4  # share of a blow that gets through the plate
const OPEN_MULT := 1.6  # wound down: the key is turning and the plate is loose
const GOLD := Color("e0c070")
const BRASS := Color("a8823a")

enum { S_SWING = 10, S_SPIN = 11, S_WOUND = 12, S_REST = 13 }

var damage := 12
var attacks := 0
var attack_cd := 0.8
var aim_dir := Vector2.DOWN
var noticed := false
var hit_now: Array = []


func _ready() -> void:
	art_id = "automaton"
	super._ready()
	attack_cd = 0.6 + randf_range(0.0, 0.8)


func _physics_process(delta: float) -> void:
	if dying_t >= 0.0:
		return
	delta *= Assists.pace()  # enemy speed assist (issue #192)
	anim_t += delta
	flash_t = maxf(flash_t - delta, 0.0)
	state_t -= delta
	attack_cd -= delta
	taunt_t = maxf(taunt_t - delta, 0.0)
	var dir := Vector2.ZERO
	if target == null or target.dead or target.global_position.distance_to(global_position) > LOSE:
		target = _find_target(AGGRO)
	if target and not noticed:
		noticed = true
		EnemyKinds.notice(self)
	match state:
		S_SWING:
			if target and state_t > SWING_TIME * 0.45:  # it settles its aim halfway through the wind-up
				aim_dir = aim_dir.slerp((target.global_position - global_position).normalized(), minf(1.0, delta * 6.0)).normalized()
			facing = aim_dir
			if state_t <= 0.0:
				_swing()
				_after_attack()
		S_SPIN:
			if state_t <= 0.0:
				_spin()
				_after_attack()
		S_WOUND:
			if state_t <= 0.0:
				Audio.sfx("cast", 0.4, -8.0, tr("An automaton winds itself back up"))
				_set_state(State.CHASE, 0.0)
		S_REST, State.STAGGER, State.RECOVER:
			if state_t <= 0.0:
				_set_state(State.CHASE, 0.0)
		_:
			var tgt: Node2D = target
			if tgt == null and goal != null and is_instance_valid(goal):
				tgt = goal
			if tgt == null:
				if state_t <= 0.0:
					state_t = randf_range(1.0, 2.2)
					wander_dir = Vector2.ZERO if randf() < 0.5 else Vector2.RIGHT.rotated(randf() * TAU)
					if global_position.distance_to(home) > 80.0:
						wander_dir = (home - global_position).normalized()
				dir = wander_dir * 0.5
			else:
				var to := tgt.global_position - global_position
				facing = to.normalized()
				if to.length() > REACH * 0.8:
					dir = facing
				if to.length() <= REACH + 6.0 and attack_cd <= 0.0 and stun_left() <= 0.0:
					hit_now.clear()
					aim_dir = facing
					if _crowded() or randf() < 0.35:
						_set_state(S_SPIN, SPIN_TIME)
						Audio.sfx("cast", 0.55, -6.0, tr("An automaton plants its feet to spin"))
					else:
						_set_state(S_SWING, SWING_TIME)
						Audio.sfx("swing", 0.6, -8.0, tr("An automaton raises its staff"))
	velocity = dir * move_speed + knockback
	knockback = knockback.move_toward(Vector2.ZERO, 900.0 * delta)
	if state in [S_SWING, S_SPIN, S_WOUND]:
		velocity = knockback * 0.3  # planted
	_slide()
	queue_redraw()


## Two heroes in reach: it spins instead of swinging.
func _crowded() -> bool:
	var n := 0
	for h in get_tree().get_nodes_in_group("heroes"):
		var hero := h as Hero
		if hero != null and not hero.dead and hero.global_position.distance_to(global_position) < SPIN_R:
			n += 1
	return n >= 2


func _after_attack() -> void:
	attacks += 1
	if attacks >= WIND_EVERY:
		attacks = 0
		_set_state(S_WOUND, WOUND_TIME)
		Audio.sfx("hit", 0.5, -6.0, tr("An automaton runs down; its key turns"))
	else:
		attack_cd = 0.9 + randf_range(0.0, 0.4)
		_set_state(S_REST, RECOVER_TIME)


func _swing() -> void:
	Fx.sweep(get_parent(), global_position + Vector2(0, -8), aim_dir.angle(), SWING_HALF, SWING_REACH, GOLD)
	Audio.sfx("heavy", 0.6, -4.0, tr("The automaton swings"))
	for n in get_tree().get_nodes_in_group("heroes"):
		var h := n as Hero
		if h == null or h.dead or hit_now.has(h):
			continue
		var to := h.global_position - global_position
		if to.length() < SWING_REACH + h.radius and absf(aim_dir.angle_to(to)) <= SWING_HALF:
			hit_now.append(h)
			if h.take_hit(Empire.damage_to_party(roundi(damage * hit_mult())), global_position, 220.0):
				Status.struck(self, h)
	if goal != null and is_instance_valid(goal) and goal.global_position.distance_to(global_position) < SWING_REACH + 8.0:
		goal.nibble(damage)


func _spin() -> void:
	Fx.ring(get_parent(), global_position + Vector2(0, -4), SPIN_R, GOLD)
	Audio.sfx("heavy", 0.7, -3.0, tr("The automaton spins"))
	for n in get_tree().get_nodes_in_group("heroes"):
		var h := n as Hero
		if h == null or h.dead or h.global_position.distance_to(global_position) > SPIN_R + h.radius:
			continue
		if h.take_hit(Empire.damage_to_party(roundi(damage * 0.85 * hit_mult())), global_position, 240.0):
			Status.struck(self, h)
	if goal != null and is_instance_valid(goal) and goal.global_position.distance_to(global_position) < SPIN_R + 8.0:
		goal.nibble(damage)


func wound_down() -> bool:
	return state == S_WOUND and dying_t < 0.0


func spinning() -> bool:
	return state == S_SPIN and dying_t < 0.0


func swinging() -> bool:
	return state == S_SWING and dying_t < 0.0


func lunge_damage() -> int:
	return damage


func _adjust_damage(amount: int) -> int:
	amount = super._adjust_damage(amount)
	if state == S_WOUND:
		return roundi(amount * OPEN_MULT)
	Fx.burst(get_parent(), global_position + Vector2(0, -14), [GOLD, Color.WHITE], 4, 40.0)  # it rings off the plate
	return maxi(1, roundi(amount * ARMOUR))


func _on_hit() -> void:
	pass  # brass does not flinch


# ---------------------------------------------------------------- drawing

func _process(delta: float) -> void:
	if art == null or dying_t >= 0.0 or not (state in [S_SWING, S_SPIN, S_WOUND]):
		if sprite != null:
			sprite.rotation = 0.0
		super._process(delta)
		return
	var row := Hero.dir_row(aim_dir if state == S_SWING else facing)
	var n := art.frames_of("attack") if art.has("attack") else 1
	var key := "attack" if art.has("attack") else "idle"
	match state:
		S_SWING:
			var k := clampf(1.0 - state_t / SWING_TIME, 0.0, 0.999)
			art.apply_frame(sprite, key, row, mini(int(k * float(n) * 0.5), n - 1))
			sprite.position = Vector2(randf_range(-0.5, 0.5), 0)
			sprite.rotation = 0.0
		S_SPIN:
			var k2 := clampf(1.0 - state_t / SPIN_TIME, 0.0, 0.999)
			art.apply_frame(sprite, key, Hero.dir_row(Vector2.RIGHT.rotated(anim_t * (4.0 + 10.0 * k2))), mini(int(k2 * float(n)), n - 1))
			sprite.position = Vector2.ZERO
			sprite.rotation = 0.0
		S_WOUND:
			art.apply_frame(sprite, "idle", row, 0)
			sprite.rotation = 0.12 * sin(anim_t * 2.0)  # slumped, swaying on its spring
			sprite.position = Vector2(0, 1)
	queue_redraw()
	overlay.queue_redraw()


func _draw() -> void:
	if dying_t >= 0.0:
		return
	draw_shadow(7.0)
	if state == S_SWING:  # the wedge the staff will sweep
		var k := clampf(1.0 - state_t / SWING_TIME, 0.0, 1.0)
		draw_set_transform(Vector2.ZERO, aim_dir.angle(), Vector2(1.0, 0.85))
		var pts := PackedVector2Array([Vector2.ZERO])
		for i in 9:
			pts.append(Vector2.RIGHT.rotated(-SWING_HALF + SWING_HALF * 2.0 * i / 8.0) * SWING_REACH)
		draw_colored_polygon(pts, Color(1, 0.3, 0.3, 0.1 + 0.2 * k))
		draw_polyline(pts + PackedVector2Array([Vector2.ZERO]), Color(Telegraph.EDGE, 0.5 + 0.4 * k), 1.0)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	elif state == S_SPIN:  # the ring the spin will cover
		var k2 := clampf(1.0 - state_t / SPIN_TIME, 0.0, 1.0)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.7))
		Telegraph.circle(self, Vector2.ZERO, SPIN_R, k2)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if art == null:
		draw_rect(Rect2(-6, -20, 12, 18), c(GOLD))
		draw_rect(Rect2(-6, -20, 12, 3), c(BRASS))


func _draw_overlay() -> void:
	super._draw_overlay()
	if dying_t >= 0.0:
		return
	if state == S_SWING or state == S_SPIN:
		Telegraph.alert(overlay, Vector2(-2, -30), 10)
	elif state == S_WOUND:  # the key in its back, turning: it is open
		var a := anim_t * 3.0
		var at := Vector2(0, -22)
		overlay.draw_line(at, at + Vector2(0, -5), BRASS, 1.0)
		overlay.draw_line(at + Vector2(0, -5) + Vector2(cos(a), sin(a) * 0.4) * -4.0, at + Vector2(0, -5) + Vector2(cos(a), sin(a) * 0.4) * 4.0, GOLD, 2.0)
		for i in 3:
			var b := anim_t * 4.0 + TAU * i / 3.0
			overlay.draw_circle(Vector2(cos(b) * 8.0, -12.0 + sin(b) * 2.0), 1.0, GOLD)
