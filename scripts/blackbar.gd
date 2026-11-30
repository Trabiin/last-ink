class_name BlackBar
extends Enemy
## Black Bar (issue #31, Chapter 5): a line of redaction that has come off the page, the Vacancy's own hand. A neat black
## bar the length of a man, with one plain word still showing through it.
## Pattern: it lines up on its target (AIM_TIME: the strip it will slide down lights up on the floor and a warning sign
## hangs over it), then slides the whole strip at speed (SLIDE_TIME). Anyone in the strip is struck and can be Erased
## (data/enemies.json "inflict"). Nothing touches it while it lines up or slides. When it stops, its word shows through
## for OPEN_TIME: that is when it can be hit, and it takes OPEN_MULT. Step out of the strip, then hit the word.

const SLIDE_LEN := 116.0
const STRIP_W := 16.0
const AIM_TIME := 0.85
const SLIDE_TIME := 0.24
const OPEN_TIME := 1.5
const OPEN_MULT := 1.25
const DRIFT_TIME := 0.6  # between its word going out and the next line-up it drifts, still open
const WORDS := ["door", "supper", "home", "back", "later", "plate", "spoon", "coat", "bed", "mother"]
const BAR := Color("0e0b12")

enum { S_AIM = 10, S_SLIDE = 11, S_OPEN = 12 }

var damage := 9
var lane_dir := Vector2.RIGHT
var lane_from := Vector2.ZERO
var lane_len := SLIDE_LEN
var word := "door"
var noticed := false
var hit_now: Array = []


func _ready() -> void:
	art_id = "blackbar"
	super._ready()
	word = WORDS[randi() % WORDS.size()]
	_set_state(S_OPEN, randf_range(0.6, 1.4))


func untargetable() -> bool:
	return state == S_AIM or state == S_SLIDE


func take_hit(amount: int, from: Vector2, force := 160.0) -> bool:
	if untargetable() and not dead:
		return false  # the blow goes through ink
	return super.take_hit(amount, from, force * 0.4)


func _physics_process(delta: float) -> void:
	if dying_t >= 0.0:
		return
	delta *= Assists.pace()  # enemy speed assist (issue #192)
	anim_t += delta
	flash_t = maxf(flash_t - delta, 0.0)
	state_t -= delta
	taunt_t = maxf(taunt_t - delta, 0.0)
	var dir := Vector2.ZERO
	if target == null or target.dead or target.global_position.distance_to(global_position) > LOSE + 60.0:
		target = _find_target(AGGRO + 60.0)
	if target and not noticed:
		noticed = true
		EnemyKinds.notice(self)
	var tgt: Node2D = target
	if tgt == null and goal != null and is_instance_valid(goal):
		tgt = goal
	match state:
		S_AIM:
			if tgt and state_t > AIM_TIME * 0.4:  # it settles its line before it goes
				lane_dir = lane_dir.slerp((tgt.global_position - global_position).normalized(), minf(1.0, delta * 6.0)).normalized()
			lane_from = global_position
			lane_len = _free_length(lane_dir)
			facing = lane_dir
			if state_t <= 0.0:
				hit_now.clear()
				_set_state(S_SLIDE, SLIDE_TIME)
				Audio.sfx("swing", 0.9, -4.0, tr("A black bar slides"))
		S_SLIDE:
			var k := clampf(1.0 - state_t / SLIDE_TIME, 0.0, 1.0)
			global_position = lane_from + lane_dir * lane_len * k
			_strike()
			if state_t <= 0.0:
				global_position = lane_from + lane_dir * lane_len
				word = WORDS[randi() % WORDS.size()]
				_set_state(S_OPEN, OPEN_TIME)
			velocity = Vector2.ZERO
			queue_redraw()
			return
		S_OPEN:
			if state_t <= 0.0:
				if tgt == null:
					_set_state(S_OPEN, 0.5)
				else:
					lane_dir = (tgt.global_position - global_position).normalized()
					lane_from = global_position
					lane_len = _free_length(lane_dir)
					_set_state(S_AIM, AIM_TIME)
					Audio.sfx("cast", 0.6, -8.0, tr("A black bar lines up"))
			elif tgt and state_t < DRIFT_TIME:
				dir = (tgt.global_position - global_position).normalized() * 0.4
		_:
			_set_state(S_OPEN, 0.4)
	velocity = dir * move_speed + knockback
	knockback = knockback.move_toward(Vector2.ZERO, 900.0 * delta)
	_slide()
	queue_redraw()


## How far it can slide along d before a wall stops it.
func _free_length(d: Vector2) -> float:
	var hit := move_and_collide(d * SLIDE_LEN, true)
	if hit == null:
		return SLIDE_LEN
	return maxf(hit.get_travel().length() - 2.0, 0.0)


## Everyone in the strip as it passes is struck once.
func _strike() -> void:
	for n in get_tree().get_nodes_in_group("heroes"):
		var h := n as Hero
		if h == null or h.dead or hit_now.has(h) or not in_lane(h.global_position, h.radius):
			continue
		var along := (h.global_position - lane_from).dot(lane_dir)
		if along > (global_position - lane_from).dot(lane_dir) + 6.0:
			continue  # not reached yet
		hit_now.append(h)
		if h.take_hit(Empire.damage_to_party(roundi(damage * hit_mult())), h.global_position - lane_dir.orthogonal() * 6.0, 180.0):
			Status.struck(self, h)
	if goal != null and is_instance_valid(goal) and not hit_now.has(goal) and in_lane(goal.global_position, 8.0):
		hit_now.append(goal)
		goal.nibble(damage)


## Is point p (with radius r) inside the strip it is lined up on?
func in_lane(p: Vector2, r := 0.0) -> bool:
	var local := (p - lane_from).rotated(-lane_dir.angle())
	return local.x >= -r and local.x <= lane_len + r and absf(local.y) <= STRIP_W / 2.0 + r


func open() -> bool:
	return state == S_OPEN and dying_t < 0.0


func aiming() -> bool:
	return state == S_AIM and dying_t < 0.0


func lunge_damage() -> int:
	return damage


func _adjust_damage(amount: int) -> int:
	amount = super._adjust_damage(amount)
	return roundi(amount * OPEN_MULT) if state == S_OPEN else amount


func _on_hit() -> void:
	pass  # ink does not flinch


# ---------------------------------------------------------------- drawing

func _process(delta: float) -> void:
	if art != null and dying_t < 0.0:
		sprite.modulate.a = 0.55 if untargetable() else 1.0  # flat and slick while it lines up and slides
	super._process(delta)


func _draw() -> void:
	if dying_t >= 0.0:
		return
	if state == S_AIM:  # the strip it is about to slide down
		var k := clampf(1.0 - state_t / AIM_TIME, 0.0, 1.0)
		draw_set_transform(Vector2.ZERO, lane_dir.angle(), Vector2.ONE)
		Telegraph.rect(self, Rect2(0, -STRIP_W / 2.0, lane_len, STRIP_W), k, k)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	elif state == S_SLIDE:  # the smear behind it
		var back := lane_from - global_position
		draw_line(Vector2(0, -6), back + Vector2(0, -6), Color(BAR, 0.5), 5.0)
	draw_shadow(6.0)
	if art == null:  # no art yet: the bar itself, drawn
		draw_rect(Rect2(-13, -10, 26, 7), BAR)


func _draw_overlay() -> void:
	super._draw_overlay()
	if dying_t >= 0.0:
		return
	if state == S_AIM:
		Telegraph.alert(overlay, Vector2(-2, -24), 10)
	elif state == S_OPEN:  # the plain word, showing through the ink: it is open
		var f := ThemeDB.fallback_font
		var fs := Access.fs(7)
		var w := f.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, Access.fs(7)).x
		var at := Vector2(-w / 2.0, -18)
		overlay.draw_rect(Rect2(at + Vector2(-2, -fs + 1), Vector2(w + 4, fs + 2)), Color(0.96, 0.94, 0.88, 0.92))
		overlay.draw_string(f, at, word, HORIZONTAL_ALIGNMENT_LEFT, -1, Access.fs(7), BAR)
