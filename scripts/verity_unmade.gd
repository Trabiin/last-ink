class_name VerityUnmade
extends Enemy
## Verity, Unmade (issue #31, Chapter 5 boss): Saint Verity Hale, former Chief Archivist of the Great Ledger, with the
## Vacancy inside her. She is still in there, and she is fighting it. A tragic fight in three parts with two breaks in
## which she wrestles the Vacancy off (docs/DESIGN.md section 10, Chapter 5).
##
## Her moves, all telegraphed:
##   Clean Page - she raises her pencil and strikes rows or columns of the room out (StruckLine, the Auditor's ink line):
##                a dotted line and a wash first, then the floor goes white; standing on it hurts and Erases.
##   Chalk      - a chalk ring under every hero (up to three); when it closes, the white falls there: a hit and Erased.
##   Drafts     - she throws pages of her own writing in a fan (Draft: a word that flies like a glob); aim lines first.
## Phases ("phase_changed", boss_fight.gd plays verity_phase2 / verity_phase3 and calls the adds):
##   1 "The Clean Page" from full to PHASE2_AT.
##   At PHASE2_AT and PHASE3_AT she RESISTS for RESIST_T: she kneels in the air holding her own wrist, nothing can hurt
##   her (she is fighting it, not you), she pushes the white back off the party (the Erased status is cured and every
##   line and ring of hers goes out), and the Vacancy sends RESIST_BARS Black Bars in her place.
##   2 "Unmade": more lines at once, two fans of drafts, quicker rings.
##   3 "The Margin": the white closes in from the walls of the room (the margin, MARGIN_MAX wide at most); standing in
##     it hurts and Erases. Keep to the middle.
## Driven by boss_fight.gd like the other bosses: it wakes her, gives her the floor and the arena, and watches
## phase_changed / dead.

signal phase_changed(phase: int)

enum Act { DORMANT, DRIFT, PAGE, CHALK, DRAFTS, RESIST }

const MAX_HP := 1300  # Chapter 5: a little longer than Low Water, with two untouchable breaks
const PHASE2_AT := 0.66
const PHASE3_AT := 0.33
const KEEP_MIN := 70.0
const KEEP_MAX := 150.0
const DRIFT_SPEED := 30.0
const PAGE_T := [0.8, 0.65, 0.6]  # the pencil raised before the lines go down
const PAGE_LINES := [2, 3, 3]
const LINE_W := 26.0
const LINE_WARN := [1.2, 1.0, 0.9]
const LINE_LAST := 2.6
const PAGE_ERASE := 3.0
const CHALK_T := [1.4, 1.15, 1.0]
const CHALK_R := 28.0
const CHALK_ERASE := 2.5
const DRAFT_T := [0.8, 0.65, 0.6]
const DRAFT_WORDS := [5, 6, 7]
const DRAFT_SPREAD := 0.8
const DRAFT_LINES := ["fondly", "sorry", "regret", "drafts", "clean", "page", "dear", "reasons", "later"]
const RESIST_T := 7.0
const RESIST_BARS := 2
const MARGIN_MAX := 56.0
const MARGIN_GROW := 8.0  # px a second the margin closes in, once phase 3 starts
const MARGIN_TICK := 0.6
const PAPER := Color("f4f2ec")
const CHALK := Color("e8e4d8")
const INK := Color("15101a")
const GOLD := Color("c9a54a")

var damage := 14  # a chalk fall
var line_damage := 9
var draft_damage := 7
var margin_damage := 6
var act: int = Act.DORMANT
var act_t := 0.0
var act_total := 1.0
var phase := 1
var aim_dir := Vector2.DOWN
var floor_node: Node
var arena := Rect2(0, 0, 576, 416)
var chalk_at: Array = []  # where the rings are, for the fall
var chalk_marks: Array = []
var lines: Array = []
var margin := 0.0
var margin_mark: FloorMark = null
var margin_tick := 0.0
var since := 0
var resisted := 0  # how many times she has held it off (two at most)
var told_resist := false


func _ready() -> void:
	art_id = "verity_unmade"
	super._ready()
	number_color = Color("e8e4f0")
	boss = true  # no stuns, and it always knows where everyone is
	max_hp = MAX_HP
	hp = MAX_HP
	xp = 120
	radius = 10.0
	move_speed = DRIFT_SPEED
	if art != null and art.frame_size.x <= 48:
		sprite.scale = Vector2(2, 2)  # the stand-in is her town sprite; the boss art is drawn at 88px
	for c in get_children():
		if c is CollisionShape2D:
			(c.shape as CircleShape2D).radius = 9.0


func wake() -> void:
	if act == Act.DORMANT:
		_go(Act.DRIFT, 0.8)


func _go(a: int, t: float) -> void:
	act = a
	act_t = t
	act_total = maxf(t, 0.01)


func ratio() -> float:
	return float(hp) / float(max_hp)


## Holding the Vacancy off: she is fighting it, not you.
func resisting() -> bool:
	return act == Act.RESIST and not dead


func untargetable() -> bool:
	return resisting()


func take_hit(amount: int, from: Vector2, force := 160.0) -> bool:
	if act == Act.DORMANT or act == Act.RESIST:
		if not dead and flash_t <= 0.0:
			Fx.damage_number(get_parent(), global_position + Vector2(0, -60), tr("no effect") if act == Act.DORMANT else tr("she is fighting it"), Color(0.85, 0.85, 0.9))
			flash_t = 0.05
		return false
	var hit := super.take_hit(amount, from, force * 0.05)
	if hit and not dead:
		if phase == 1 and ratio() <= PHASE2_AT:
			_start_phase(2)
		elif phase == 2 and ratio() <= PHASE3_AT:
			_start_phase(3)
	return hit


func _on_hit() -> void:
	pass


func taunt(h: Hero, time: float) -> void:
	taunter = h
	taunt_t = time * 0.5


## Between phases she wrestles the Vacancy off for a few seconds.
func _start_phase(p: int) -> void:
	phase = p
	resisted += 1
	_clear_marks()
	_go(Act.RESIST, RESIST_T)
	for h in get_tree().get_nodes_in_group("heroes"):  # she pushes the white back off the party
		var hero := h as Hero
		if hero != null and not hero.dead:
			Status.cure(hero, ["erase"])
	Fx.ring(get_parent(), global_position + Vector2(0, -20), 90.0, PAPER)
	Fx.burst(get_parent(), global_position + Vector2(0, -40), [PAPER, INK, GOLD], 30, 120.0)
	var scene := get_tree().current_scene
	if scene != null and scene.has_method("shake"):
		scene.shake(4.0)
	_call_bars()
	phase_changed.emit(p)
	if not told_resist:
		told_resist = true
		_say(tr("She is holding it off. Nothing can hurt her now: deal with the bars it sends instead."))


## The Vacancy sends its bars while she holds it.
func _call_bars() -> void:
	var scene := get_tree().current_scene
	var mission: Dictionary = scene.get("mission") if scene != null and scene.get("mission") is Dictionary else {}
	for i in RESIST_BARS:
		var side := -1.0 if i % 2 == 0 else 1.0
		var p := Vector2(arena.get_center().x + side * arena.size.x * 0.35, arena.position.y + arena.size.y * (0.4 + 0.2 * i))
		for e in EnemyKinds.spawn(get_parent(), p, mission, "blackbar"):
			Fx.burst(get_parent(), e.global_position + Vector2(0, -8), [INK, PAPER], 8, 50.0)
			if scene != null and scene.has_method("_on_enemy_died"):
				e.died.connect(scene._on_enemy_died)


func _say(text: String) -> void:
	var scene := get_tree().current_scene
	if scene != null and scene.get("hud") != null:
		scene.hud.say(text, 3.5)


func _physics_process(delta: float) -> void:
	if dying_t >= 0.0:
		return
	delta *= Assists.pace()  # enemy speed assist (issue #192)
	anim_t += delta
	flash_t = maxf(flash_t - delta, 0.0)
	taunt_t = maxf(taunt_t - delta, 0.0)
	act_t -= delta
	var dir := Vector2.ZERO
	if act != Act.DORMANT and (target == null or target.dead or taunt_t > 0.0):
		target = _find_target(2000.0)
	if phase == 3 and act != Act.RESIST:
		_margin_step(delta)
	match act:
		Act.DORMANT:
			pass
		Act.DRIFT:
			if target:
				var to := target.global_position - global_position
				facing = facing.slerp(to.normalized(), minf(1.0, delta * 3.0)).normalized()
				if to.length() < KEEP_MIN:
					dir = -to.normalized()
				elif to.length() > KEEP_MAX:
					dir = to.normalized()
				else:
					dir = to.normalized().orthogonal() * 0.5
			if act_t <= 0.0 and target:
				_choose()
		Act.PAGE:
			if act_t <= 0.0:
				_page()
				_go(Act.DRIFT, 0.9 if phase == 1 else 0.6)
		Act.CHALK:
			if act_t <= 0.0:
				_chalk_fall()
				_go(Act.DRIFT, 0.8 if phase == 1 else 0.55)
		Act.DRAFTS:
			if target and act_t > act_total * 0.4:
				aim_dir = aim_dir.slerp((target.global_position - global_position).normalized(), minf(1.0, delta * 6.0)).normalized()
			facing = aim_dir
			if act_t <= 0.0:
				_drafts(aim_dir)
				if phase >= 2:
					_drafts(aim_dir.rotated(DRAFT_SPREAD * 1.6 * (1.0 if randf() < 0.5 else -1.0)))
				_go(Act.DRIFT, 0.8 if phase == 1 else 0.55)
		Act.RESIST:
			if act_t <= 0.0:
				_go(Act.DRIFT, 0.6)
				Audio.sfx("burst", 0.5, -2.0, tr("The Vacancy takes hold of Verity again"))
	velocity = dir * move_speed * (1.2 if phase >= 2 else 1.0) + knockback
	knockback = knockback.move_toward(Vector2.ZERO, 900.0 * delta)
	if act == Act.RESIST:
		velocity = Vector2.ZERO
	_slide()
	_keep_in_arena()
	queue_redraw()


func _keep_in_arena() -> void:
	var inner := arena.grow(-(28.0 + margin))
	if inner.size.x > 0 and inner.size.y > 0:
		global_position = Vector2(clampf(global_position.x, inner.position.x, inner.end.x), clampf(global_position.y, inner.position.y, inner.end.y))


func _choose() -> void:
	since += 1
	var r := randf()
	if since % 3 == 0 or r < 0.3:
		_go(Act.PAGE, PAGE_T[phase - 1])
		Audio.sfx("cast", 0.55, -2.0, tr("Verity raises her pencil"))
	elif r < 0.62:
		_start_chalk()
	else:
		aim_dir = (target.global_position - global_position).normalized()
		_go(Act.DRAFTS, DRAFT_T[phase - 1])
		Audio.sfx("talk", 0.5, -4.0, tr("Verity gathers up her pages"))


# ---------------------------------------------------------------- Clean Page

## Rows or columns of the room struck out: one through each of the nearest heroes, the rest spread out.
func _page() -> void:
	var n: int = PAGE_LINES[phase - 1]
	var heroes := _live_heroes()
	heroes.shuffle()
	var horiz := randf() < 0.5
	for i in n:
		var at: Vector2
		if i < heroes.size():
			at = (heroes[i] as Hero).global_position
		else:
			at = Vector2(randf_range(arena.position.x, arena.end.x), randf_range(arena.position.y, arena.end.y))
		_line(horiz if i % 2 == 0 or phase == 1 else not horiz, at)
	Fx.burst(get_parent(), global_position + Vector2(0, -50), [PAPER, INK], 12, 60.0)
	Audio.sfx("swing", 0.6, -4.0, tr("Verity strikes lines out of the room"))


func _line(horiz: bool, at: Vector2) -> void:
	if floor_node == null:
		return
	var l := StruckLine.new()
	if horiz:
		var y := clampf(at.y, arena.position.y + LINE_W / 2.0, arena.end.y - LINE_W / 2.0)
		l.rect = Rect2(arena.position.x, y - LINE_W / 2.0, arena.size.x, LINE_W)
	else:
		var x := clampf(at.x, arena.position.x + LINE_W / 2.0, arena.end.x - LINE_W / 2.0)
		l.rect = Rect2(x - LINE_W / 2.0, arena.position.y, LINE_W, arena.size.y)
	l.warn = LINE_WARN[phase - 1]
	l.last = LINE_LAST
	l.damage = roundi(line_damage * hit_mult())
	l.erase_time = PAGE_ERASE
	floor_node.add_child(l)
	lines.append(l)


# ---------------------------------------------------------------- Chalk

func _start_chalk() -> void:
	chalk_at.clear()
	for h in _live_heroes().slice(0, 3):
		chalk_at.append((h as Hero).global_position)
	if chalk_at.is_empty():
		_go(Act.DRIFT, 0.5)
		return
	_go(Act.CHALK, CHALK_T[phase - 1])
	Audio.sfx("cast", 0.5, -4.0, tr("Verity chalks rings on the floor"))
	if floor_node != null:
		for p in chalk_at:
			var m := FloorMark.put(self, _paint_chalk)
			m.global_position = p
			chalk_marks.append(m)


func _paint_chalk(ci: CanvasItem) -> void:
	if act != Act.CHALK:
		return
	var k := clampf(1.0 - act_t / act_total, 0.0, 1.0)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.6))
	Telegraph.circle(ci, Vector2.ZERO, CHALK_R, k)
	ci.draw_arc(Vector2.ZERO, CHALK_R + 1.0, 0, TAU * k, 32, CHALK, 1.5)  # the chalk going round
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _chalk_fall() -> void:
	_drop_chalk_marks()
	for p in chalk_at:
		Fx.ring(get_parent(), p, CHALK_R, PAPER)
		Fx.burst(get_parent(), p + Vector2(0, -6), [PAPER, CHALK, Color.WHITE], 14, 90.0)
		for h in _live_heroes():
			var hero := h as Hero
			var d: Vector2 = hero.global_position - p
			if Vector2(d.x, d.y / 0.6).length() <= CHALK_R + hero.radius:
				if hero.take_hit(Empire.damage_to_party(roundi(damage * hit_mult())), p, 180.0):
					Status.apply(hero, "erase", CHALK_ERASE)
	chalk_at.clear()
	Audio.sfx("burst", 0.6, -2.0, tr("The white falls where the rings were"))


func _drop_chalk_marks() -> void:
	for m in chalk_marks:
		if is_instance_valid(m):
			(m as Node).queue_free()
	chalk_marks.clear()


# ---------------------------------------------------------------- Drafts

func _drafts(d: Vector2) -> void:
	var n: int = DRAFT_WORDS[phase - 1]
	for i in n:
		var w := Draft.new()
		var a := -DRAFT_SPREAD + DRAFT_SPREAD * 2.0 * float(i) / float(maxi(n - 1, 1))
		w.word = str(DRAFT_LINES[randi() % DRAFT_LINES.size()])
		w.kind = "verity"
		w.position = global_position + Vector2(0, -30)
		w.dir = d.rotated(a)
		w.speed = 105.0 if phase == 1 else 125.0
		w.range_left = 250.0
		w.damage = roundi(draft_damage * hit_mult())
		get_parent().add_child(w)
	Audio.sfx("talk", 0.45, -2.0, tr("Verity throws her pages"))


# ---------------------------------------------------------------- the Margin (phase 3)

func _margin_step(delta: float) -> void:
	margin = minf(margin + MARGIN_GROW * delta, MARGIN_MAX)
	if margin_mark == null and floor_node != null:
		margin_mark = FloorMark.put(self, _paint_margin)
		margin_mark.global_position = Vector2.ZERO
	margin_tick -= delta
	if margin_tick > 0.0:
		return
	margin_tick = MARGIN_TICK
	for h in _live_heroes():
		var hero := h as Hero
		if in_margin(hero.global_position):
			if hero.take_hit(Empire.damage_to_party(roundi(margin_damage * hit_mult())), arena.get_center(), -60.0):
				Status.apply(hero, "erase", 1.5)


## Is p in the white closing in from the walls?
func in_margin(p: Vector2) -> bool:
	return margin > 1.0 and not arena.grow(-margin).has_point(p)


func _paint_margin(ci: CanvasItem) -> void:
	if margin <= 0.5 or dead:
		return
	var inner := arena.grow(-margin)
	var col := Color(PAPER, 0.9)
	ci.draw_rect(Rect2(arena.position, Vector2(arena.size.x, margin)), col)
	ci.draw_rect(Rect2(Vector2(arena.position.x, inner.end.y), Vector2(arena.size.x, margin)), col)
	ci.draw_rect(Rect2(Vector2(arena.position.x, inner.position.y), Vector2(margin, inner.size.y)), col)
	ci.draw_rect(Rect2(Vector2(inner.end.x, inner.position.y), Vector2(margin, inner.size.y)), col)
	ci.draw_rect(inner, Color(INK, 0.6), false, 1.0)  # the ruled edge of the page
	if Access.danger_patterns:
		var x := arena.position.x
		while x < arena.end.x:
			ci.draw_line(Vector2(x, arena.position.y), Vector2(x + margin, arena.position.y + margin), Color(INK, 0.25), 1.0)
			x += 10.0


# ---------------------------------------------------------------- helpers

func _live_heroes() -> Array:
	var out := []
	for h in get_tree().get_nodes_in_group("heroes"):
		var hero := h as Hero
		if hero != null and not hero.dead:
			out.append(hero)
	return out


func _clear_marks() -> void:
	_drop_chalk_marks()
	chalk_at.clear()
	for l in lines:
		if is_instance_valid(l):
			(l as Node).queue_free()
	lines.clear()


func _on_death() -> void:
	_clear_marks()
	if margin_mark != null and is_instance_valid(margin_mark):
		margin_mark.queue_free()
	margin_mark = null
	margin = 0.0
	super._on_death()
	for e in get_tree().get_nodes_in_group("enemies"):  # the bars go back on the page
		if e != self and not (e as Enemy).dead:
			(e as Enemy).erase_out()  # a bar that is lining up or sliding goes too
	var scene := get_tree().current_scene
	if scene != null and scene.has_method("shake"):
		scene.shake(5.0)


func _exit_tree() -> void:
	_drop_chalk_marks()
	if margin_mark != null and is_instance_valid(margin_mark):
		margin_mark.queue_free()


# ---------------------------------------------------------------- drawing

func _process(delta: float) -> void:
	if art == null:
		if dying_t >= 0.0:
			dying_t += delta
			modulate.a = clampf(1.0 - dying_t / 2.0, 0.0, 1.0)
			if dying_t > 2.0:
				queue_free()
		queue_redraw()
		return
	var row := Hero.dir_row(aim_dir if act == Act.DRAFTS else facing)
	var lift := -10.0 + sin(anim_t * 2.2) * 2.0  # she stands on the air
	if dying_t >= 0.0:
		dying_t += delta
		var long := 2.6
		if art.has("death"):
			art.apply(sprite, "death", Hero.dir_row(Vector2.DOWN), dying_t)
		else:
			art.apply_frame(sprite, "idle", Hero.dir_row(Vector2.DOWN), 0)
		sprite.position = Vector2(0, lift * maxf(1.0 - dying_t / long, 0.0))
		modulate.a = clampf(1.0 - maxf(dying_t - long * 0.5, 0.0) / (long * 0.5), 0.0, 1.0)
		if dying_t > long:
			queue_free()
		return
	sprite.position = Vector2(0, lift)
	sprite.self_modulate = Color(1, 1, 1) if act == Act.RESIST else Color(0.92, 0.92, 1.0)
	if flash_t > 0.0 and art.has("hurt") and act != Act.RESIST:
		art.apply(sprite, "hurt", row, 0.12 - flash_t)
	else:
		var k := clampf(1.0 - act_t / act_total, 0.0, 0.999)
		match act:
			Act.PAGE, Act.CHALK, Act.DRAFTS:
				var key := "cast" if art.has("cast") else ("attack" if art.has("attack") else "idle")
				art.apply_frame(sprite, key, row, mini(int(k * float(art.frames_of(key))), art.frames_of(key) - 1))
			Act.RESIST:
				var key2 := "resist" if art.has("resist") else ("hurt" if art.has("hurt") else "idle")
				art.apply_frame(sprite, key2, Hero.dir_row(Vector2.DOWN), 0)
				sprite.position = Vector2(randf_range(-0.6, 0.6), lift + 6.0)  # down on one knee in the air
			_:
				art.apply(sprite, "walk" if velocity.length() > 5.0 else "idle", row, anim_t)
	queue_redraw()
	overlay.queue_redraw()


func _draw() -> void:
	if dying_t >= 0.0:
		draw_shadow(10.0 * modulate.a)
		return
	if act == Act.DRAFTS:  # where the pages will fly
		var k := 1.0 - act_t / act_total
		var n: int = DRAFT_WORDS[phase - 1]
		for i in n:
			var a := -DRAFT_SPREAD + DRAFT_SPREAD * 2.0 * float(i) / float(maxi(n - 1, 1))
			var d := aim_dir.rotated(a)
			Telegraph.aim(self, d * 16.0, d, 4, 12.0, k)
	draw_shadow(10.0)
	if act == Act.RESIST:  # the white held back a yard round her
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.6))
		draw_arc(Vector2.ZERO, 30.0 + sin(anim_t * 6.0) * 2.0, 0, TAU, 32, Color(PAPER, 0.8), 2.0)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if art == null:
		draw_rect(Rect2(-8, -46, 16, 40), PAPER)
		draw_rect(Rect2(-6, -52, 12, 4), INK)


func _draw_overlay() -> void:
	if dying_t >= 0.0:
		return
	if act in [Act.PAGE, Act.CHALK, Act.DRAFTS]:
		Telegraph.alert(overlay, Vector2(-3, -74), 12)
	if act != Act.RESIST:  # the black bars over her eyes
		overlay.draw_rect(Rect2(-6, -62 + sin(anim_t * 2.2) * 2.0, 12, 3), INK)
	if taunt_t > 0.0:
		overlay.draw_rect(Rect2(-1.5, -80, 3, 3), Color("f2a65a"))


## One page of her writing, thrown: flies and hurts like a Spitter's glob, drawn as the word in her hand, ink on paper.
class Draft extends HostWord:
	func _pop() -> void:
		Fx.burst(get_parent(), global_position, [VerityUnmade.PAPER, VerityUnmade.INK], 6, 45.0)
		queue_free()

	func _draw() -> void:
		draw_set_transform(Vector2(0, 6), 0.0, Vector2(1.0, 0.4))
		draw_circle(Vector2.ZERO, 4.0, Color(0, 0, 0, 0.3))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		var font := ThemeDB.fallback_font
		var shown := tr(word)
		var fs := Access.fs(8)
		var w := font.get_string_size(shown, HORIZONTAL_ALIGNMENT_LEFT, -1, Access.fs(8)).x
		var at := Vector2(-w / 2.0, 3.0 + sin(t * 10.0) * 0.8)
		draw_rect(Rect2(at + Vector2(-2, -fs + 1), Vector2(w + 4, fs + 2)), Color(VerityUnmade.PAPER, 0.95))
		draw_string(font, at, shown, HORIZONTAL_ALIGNMENT_LEFT, -1, Access.fs(8), VerityUnmade.INK)
