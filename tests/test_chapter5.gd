extends "res://tests/test_case.gd"
## Chapter 5: The Gilded Spire, Verity, Unmade (issue #31). The end of Chapter 4 opens the capital, the beats play in
## order behind their Renown gates, each story mission launches on its own map and runs its steps, Verity's fight
## plays its three parts (with her two breaks, when she resists the Vacancy and cannot be hurt, and the margin
## closing in), the four new enemies keep their tells and their openings, the Lower Chancery sends its spoiled ink,
## the fight locks the betrayal (#186), and old saves give Ledsham to the Chancery.

const MAIN := "res://scenes/main.tscn"
const HUB := "res://scenes/hub.tscn"
const CH5 := ["ch5_tollmarch", "ch5_scribes", "ch5_ledger", "ch5_verity"]
const KINDS := ["automaton", "copyclerk", "sealbearer", "blackbar"]
const HELD := ["meadow", "oldmill", "lampwick", "saltreed", "candlemere", "ossuary", "quillpine", "goldwash", "terraces",
		"lanternquay", "halfwave", "lighthouse", "inkmere"]

var Empire: Node
var Saves: Node


func before_each() -> void:
	Empire = autoload("Empire")
	Saves = autoload("Saves")
	runner.clear_scratch()
	Saves.pending = {}
	Empire.reset()
	for t in Help.topics():
		Help.mark(t["id"])


func after_each() -> void:
	tree.paused = false
	Engine.time_scale = 1.0
	Assists.pace_i = 0


## A story campaign that has just broken Low Water, holding fourteen provinces with Hollowmark (Chapter 5's start).
func _ch4_done() -> void:
	Empire.reset()
	Story.begin()
	for pid in HELD:
		Empire.territory().find(pid)["owner"] = "you"
	for id in ["gristle", "ninefingers", "abeyance", "velvette", "hortense", "saffron", "nan", "ilse", "kerra"]:
		Empire.recruits[id] = {"role": "idle", "target": "", "injured": 0}
	for m in ["meadow_prologue", "ch1_breakout", "act1_concord", "auditor_duel", "ch2_candleford", "ch2_hall", "ch2_crypt", "ch2_abbot",
			"ch3_quay", "ch3_masquerade", "ch3_shallows", "ch3_wharf", "ch3_host", "ch4_harbour", "ch4_mirror", "ch4_light", "ch4_lowwater"]:
		Empire.missions_cleared.append(m)
	for t in ["meadow_intro", "ch1_arrest", "ch1_takeover", "act1_rumours", "act1_writ", "act1_concord_after",
			"act1_end", "ch2_bells", "ch2_candleford_after", "ch2_hall_ready", "ch2_hall_after", "ch2_hild", "ch2_verity_after", "ch2_end",
			"ch3_invitation", "ch3_quay_after", "ch3_masquerade_after", "ch3_two_rapiers", "ch3_wharf_after", "ch3_end",
			"ch4_tide", "ch4_harbour_after", "ch4_mirror_after", "ch4_light_after", "ch4_verity", "ch4_end"]:
		Dialogue.mark_seen("talk:" + t)
	for r in ["abbey", "causeway", "coast"]:
		Empire.open_region(r, true)
	Empire.res["renown"] = 96


func _clear(ids: Array) -> void:
	for id in ids:
		if not id in Empire.missions_cleared:
			Empire.missions_cleared.append(id)


func _seen(ids: Array) -> void:
	for t in ids:
		Dialogue.mark_seen("talk:" + t)


func _inner(main: Node) -> MissionObjectives:
	return main.objective.inner if main.objective._inner_ready else null


func _offered(pid: String, id: String) -> Array:
	return Missions.list_for_province(pid).filter(func(m): return m["id"] == id)


func _blocker(pid: String, id: String) -> String:
	var o := _offered(pid, id)
	return str(o[0].get("blocker", "")) if o.size() == 1 else "<not offered>"


# ---------------------------------------------------------------- data

func test_chapter_data_hangs_together() -> void:
	var last := 74
	for id in CH5:
		var m := Missions.find(id)
		if not check(not m.is_empty(), "%s exists" % id):
			continue
		check(m.get("story", false), "%s is a story mission" % id)
		check(FileAccess.file_exists(str(m["map"])), "%s map %s exists" % [id, m["map"]])
		check_eq(Empire.territory().find(m["province"]).get("region", ""), "spire", "%s is in the capital region" % id)
		var gate := int(m.get("gate", {}).get("renown", 0))
		check(gate >= 78 and gate > last, "%s continues the Renown gates from Chapter 4 (%d)" % [id, gate])
		last = gate
	for kind in KINDS:
		check(EnemyKinds.data()["kinds"].has(kind), "enemy kind %s" % kind)
	check(BossFight.BOSSES.has("verity"), "Verity is a boss")
	for t in ["verity_intro", "verity_phase2", "verity_phase3", "verity_outro"]:
		check(not Dialogue.talk(t).is_empty(), "Verity's %s" % t)
	check_eq(Empire.faction("chancery").get("province", ""), "ledgerside", "the Lower Chancery sit at Ledsham")
	check_eq(Empire.territory().find("ledgerside").get("owner", ""), "chancery", "and own it")
	for pid in ["tollmarch", "ledgerside", "spire", "goldwash"]:
		check(EnemyKinds.data()["rosters"].has(pid), "%s has its own roster" % pid)
	var pool: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/provinces.json"))["biomes"]["capital"]["maps"]
	check(pool.size() >= 3, "the capital biome has its patrol maps")
	for mp in pool:
		check(FileAccess.file_exists("res://maps/%s.txt" % mp), "capital map %s exists" % mp)
	var chapters: Array = Journal.data().get("chapters", []).map(func(c): return c["id"])
	check("ch5" in chapters, "the journal has a Chapter 5")
	var goals := 0
	for g in Story.data()["goals"]:
		if g.get("chapter", "") == "ch5":
			goals += 1
			check(g.has("show"), "Chapter 5 goal '%s' stays hidden until its beat" % g["text"])
	check(goals >= 5, "Chapter 5 has its quest log goals (%d)" % goals)
	for id in ["ned", "honoria"]:
		check(not Empire.recruit(id).is_empty(), "%s is a recruit" % id)
	var codex := {}
	for j in Journal.data().get("codex", []):
		codex[str(j.get("id", ""))] = true
	for id in ["faction_chancery", "enemy_verity"]:
		check(codex.has(id), "codex entry %s" % id)
	check(FileAccess.file_exists("res://assets/portraits/verity.png"), "Verity keeps her own portrait")
	check(FileAccess.file_exists("res://assets/sprites/verity_unmade/rot/south.png") or DirAccess.dir_exists_absolute("res://assets/sprites/verity_unmade"), "the boss has its own sprite set (Verity's town sprite is untouched)")


## Chapter 5's betrayal hook (#186): the fight with Verity locks the betrayer, and the scene follows the end of the
## chapter.
func test_verity_locks_the_betrayal() -> void:
	check_eq(str(Missions.find("ch5_verity").get("on_success", {}).get("betrayal", "")), "lock", "ch5_verity carries the hook")
	_ch4_done()
	check(not Betrayal.locked(), "not locked before the Ledger Room")
	Missions.story_effects(Missions.find("ch5_verity"))
	check(Betrayal.locked(), "beating Verity locks it")
	var beats: Array = Story.data()["beats"]
	var end_i := -1
	var scene_i := -1
	for i in beats.size():
		if str(beats[i].get("talk", "")) == "ch5_end":
			end_i = i
		if str(beats[i].get("pick", "")) == "scene":
			scene_i = i
	check(end_i >= 0 and end_i < scene_i, "the end of Chapter 5 plays before the betrayal scene")


# ---------------------------------------------------------------- story flow in town

func test_ch4_end_opens_the_capital() -> void:
	_ch4_done()
	check(not "spire" in Empire.regions_open, "the capital is under the fog before the summons")
	Empire.territory().find("inkmere")["owner"] = "free"
	check_eq(Story.next_beat().get("talk", ""), "", "thirteen provinces: the capital does not bother with you yet")
	Empire.territory().find("inkmere")["owner"] = "you"
	var hub := await goto(HUB, 20)
	if hub == null:
		return
	if not check(hub.dialogue_box.visible and hub.story_beat.get("talk", "") == "ch5_summons", "the summons arrives"):
		return
	hub.dialogue_box._close()
	await frames(3)
	check("spire" in Empire.regions_open, "the summons lifts the fog over the capital")
	check(hub.chapter_card.visible, "the Chapter 5 card shows")
	hub.chapter_card.hide()
	hub.chapter_card.closed.emit()
	await frames(3)
	check(not _offered("tollmarch", "ch5_tollmarch").is_empty(), "the Tollmarch offers The Toll Wall")


func test_beats_play_in_order() -> void:
	_ch4_done()
	_seen(["ch5_summons"])
	Empire.open_region("spire", true)
	Empire.territory().find("goldwash")["owner"] = "free"
	check_eq(Story.next_beat().get("talk", ""), "", "nothing until the toll wall")
	Empire.res["renown"] = 70
	check(_blocker("tollmarch", "ch5_tollmarch") != "", "the toll wall wants Renown")
	Empire.res["renown"] = 96
	check_eq(_blocker("tollmarch", "ch5_tollmarch"), "", "with Renown the queue moves")
	_clear(["ch5_tollmarch"])
	check_eq(Story.next_beat().get("talk", ""), "ch5_tollmarch_after", "after the toll wall")
	_seen(["ch5_tollmarch_after"])
	check(_blocker("ledgerside", "ch5_scribes") != "", "the Great Sitting is locked until you hold Goldwash")
	Empire.territory().find("goldwash")["owner"] = "you"
	check_eq(_blocker("ledgerside", "ch5_scribes"), "", "holding Goldwash gets the grain carts in")
	_clear(["ch5_scribes"])
	check_eq(Story.next_beat().get("talk", ""), "ch5_scribes_after", "after the Sitting")
	_seen(["ch5_scribes_after"])
	check(_blocker("spire", "ch5_ledger") != "", "the Great Ledger is locked until somebody governs Goldwash")
	Empire.recruits["gristle"] = {"role": "governor", "target": "goldwash", "injured": 0}
	check_eq(_blocker("spire", "ch5_ledger"), "", "a governor at Goldwash keeps the carts running")
	_clear(["ch5_ledger"])
	check_eq(Story.next_beat().get("talk", ""), "ch5_ledger_after", "after the Ledger")
	_seen(["ch5_ledger_after"])
	var next := str(Story.next_beat().get("talk", ""))
	check(next == "ch5_letter" or next == "", "the letter, or a betrayal letter first (%s)" % next)
	_seen(["ch5_letter"])
	check(_blocker("spire", "ch5_verity").contains("Neutral"), "Verity waits until the Chancery are Neutral (%s)" % _blocker("spire", "ch5_verity"))
	Empire.change_standing("chancery", 40, "test", true)
	check_eq(_blocker("spire", "ch5_verity"), "", "Neutral gets the key to the Ledger Room")
	_clear(["ch5_verity"])
	check_eq(Story.next_beat().get("talk", ""), "ch5_end", "the end of Chapter 5")


# ---------------------------------------------------------------- story effects and the Chancery

func test_story_effects_apply() -> void:
	_ch4_done()
	Empire.open_region("spire", true)
	var before: int = Empire.standing_of("chancery")
	Missions.story_effects(Missions.find("ch5_tollmarch"))
	check(Empire.standing_of("chancery") > before, "the clerks remember who opened the gate")
	Missions.story_effects(Missions.find("ch5_scribes"))
	check(Empire.recruits.has("ned"), "Ned joins after the Sitting")


func test_friendly_chancery_sends_the_spoiled_ink() -> void:
	_ch4_done()
	Empire.open_region("spire", true)
	check_eq(Empire.chancery_ink(), 0, "nothing while they are unfriendly")
	Empire.change_standing("chancery", 120, "test", true)
	check_eq(Empire.chancery_ink(), Empire.CHANCERY_INK, "a Friendly Chancery sends its spoiled copies")
	var found := false
	for line in Empire.ledger():
		if str(line.get("label", "")).contains("Chancery"):
			found = int(line.get("ink", 0)) == Empire.CHANCERY_INK
	check(found, "and the ledger shows the ink")


func test_old_save_gives_ledsham_to_the_chancery() -> void:
	var r: Dictionary = Saves.parse(FileAccess.get_file_as_string("res://tests/fixtures/saves/20261130_chapter5__table_day96_after_ch4.json"))
	if not check_eq(r["status"], Saves.GOOD, "save from before Chapter 5 reads"):
		return
	Empire.from_dict(r["data"]["empire"])
	check_eq(Empire.territory().find("ledgerside")["owner"], "chancery", "Ledsham belongs to the Lower Chancery")
	check_eq(Empire.territory().find("saltgrave")["owner"], "moot", "Trevail stays with the Moot")
	check_eq(Empire.tier_of("chancery"), "wary", "the Chancery start Wary")


# ---------------------------------------------------------------- missions in the real scene

func _launch(id: String) -> Node:
	var m := Missions.find(id)
	Missions.launch(m)
	var main := await wait_scene(MAIN)
	if main == null:
		return null
	check_eq(main.mission.get("id", ""), id, "%s running" % id)
	await frames(5)
	return main


## Walks a script mission's steps the quick way (as in test_chapter4.gd).
func _walk_steps(main: Node, inner: MissionScript, id: String) -> void:
	var guard := 0
	while inner.step < inner.steps.size() and guard < 60 and not main.objective.failed():
		guard += 1
		var st: Dictionary = inner.st
		match str(st.get("do", "")):
			"talk":
				if main.dialogue_box.visible:
					main.dialogue_box._close()
			"goto":
				main.leader.global_position = inner.spot(st.get("at", "start"))
			"clear":
				for e in inner.wave.duplicate():
					if not is_instance_valid(e) or e.dead:
						continue
					e.erase_out()  # Black Bars lining up cannot be hit
			"hold":
				inner.step_t = float(st.get("seconds", 30.0))
			"use":
				for c in inner.works:
					c.progress = 1.0
					c.done = true
			"exit":
				main.leader.global_position = inner.exit_pos
		await frames(4)
	check(not main.objective.failed(), "%s did not fail on the way (%s)" % [id, main.objective.inner.fail_why if inner else ""])
	check(inner.step >= inner.steps.size(), "%s ran every step (stuck at %d: %s)" % [id, inner.step, inner.st])


func test_story_missions_run_their_steps() -> void:
	_ch4_done()
	Empire.open_region("spire", true)
	Empire.recruits["gristle"] = {"role": "governor", "target": "goldwash", "injured": 0}
	_seen(["ch5_summons", "ch5_tollmarch_after", "ch5_scribes_after"])
	for id in ["ch5_tollmarch", "ch5_scribes", "ch5_ledger"]:
		var main := await _launch(id)
		if main == null:
			continue
		var inner := _inner(main) as MissionScript
		if not check(inner != null, "%s runs as a script" % id):
			continue
		await _walk_steps(main, inner, id)
		main._show_results("success")
		await frames(3)
		main._on_results_confirmed()
		await wait_scene(HUB)
		check(Missions.cleared(id), "%s cleared" % id)
	check(Empire.recruits.has("ned"), "Ned came home")


func test_verity_fight() -> void:
	_ch4_done()
	Empire.open_region("spire", true)
	_clear(["ch5_tollmarch", "ch5_scribes", "ch5_ledger"])
	_seen(["ch5_summons", "ch5_ledger_after", "ch5_letter"])
	Empire.change_standing("chancery", 40, "test", true)
	Progress.award(PartyPicker.mission_party(), Progress.xp_to_reach(18))
	var main := await _launch("ch5_verity")
	if main == null:
		return
	if main.dialogue_box.visible:
		main.dialogue_box._close()
	await frames(30)
	var v: VerityUnmade = null
	for e in main.entities.get_children():
		if e is VerityUnmade:
			v = e
	if not check(v != null, "Verity is in the Ledger Room"):
		return
	check(not v.take_hit(10, v.global_position + Vector2(10, 0)), "before she wakes: no effect")
	main.leader.global_position = v.global_position + Vector2(0, 90)
	for i in 30:
		if main.dialogue_box.visible:
			break
		await frames(2)
	check(main.dialogue_box.visible, "she speaks when she wakes (verity_intro)")
	main.dialogue_box._close()
	await frames(10)
	check(v.act != VerityUnmade.Act.DORMANT, "and she rises")

	var hero: Hero = main.leader
	for h in main.heroes:
		if h != hero:
			h.set_physics_process(false)
			h.global_position = v.arena.position + Vector2(40, 40)
	v.set_physics_process(false)

	# The Clean Page: a struck line through the hero hurts and Erases once the pen has crossed.
	hero.global_position = v.arena.get_center() + Vector2(0, 60)
	v._line(true, hero.global_position)
	var line: StruckLine = v.lines[-1]
	check(line.rect.grow(hero.radius).has_point(hero.global_position), "the line runs through the hero")
	var hp0 := hero.hp
	line.t = line.warn + StruckLine.SWEEP + 0.01
	line._hurt()
	check(hero.hp < hp0, "standing on a clean page hurts (%d -> %d)" % [hp0, hero.hp])
	check(Status.has(hero, "erase"), "and Erases")
	Status.cure(hero, ["erase"])

	# Chalk: a ring under the hero; stepping out of it before it closes spares them.
	v._start_chalk()
	check(not v.chalk_at.is_empty(), "a chalk ring under each hero")
	hero.global_position += Vector2(VerityUnmade.CHALK_R * 2.5, 0)
	hero.invuln_t = 0.0
	var hp1 := hero.hp
	v._chalk_fall()
	check_eq(hero.hp, hp1, "out of the ring, the white misses you")

	# Phase 2 at two thirds: she resists, cannot be hurt, pushes the white back and the Vacancy sends its bars.
	Status.apply(hero, "erase", 5.0)
	v.set_physics_process(true)
	v.hp = int(v.max_hp * 0.64)
	v.invuln_t = 0.0
	v.take_hit(1, v.global_position + Vector2(10, 0))
	await frames(6)
	check_eq(v.phase, 2, "below two thirds she is Unmade")
	check(v.resisting(), "and holds the Vacancy off")
	check(not Status.has(hero, "erase"), "she pushes the white back off the party")
	check(not v.take_hit(50, v.global_position + Vector2(10, 0)), "she is fighting it, not you: no effect")
	var bars := 0
	for e in main.get_tree().get_nodes_in_group("enemies"):
		if e is BlackBar and not (e as Enemy).dead:
			bars += 1
	check(bars >= VerityUnmade.RESIST_BARS, "the Vacancy sends its Black Bars (%d)" % bars)
	check(main.dialogue_box.visible, "the break has its scene (verity_phase2)")
	main.dialogue_box._close()
	await frames(4)
	v.act_t = 0.0
	await frames(4)
	check(not v.resisting(), "the break ends")

	# Phase 3 at one third: the margin closes in from the walls.
	v.hp = int(v.max_hp * 0.3)
	v.invuln_t = 0.0
	v.take_hit(1, v.global_position + Vector2(10, 0))
	await frames(6)
	check_eq(v.phase, 3, "below a third: the Margin")
	if main.dialogue_box.visible:
		main.dialogue_box._close()
	v.act_t = 0.0
	await frames(4)
	v.margin = VerityUnmade.MARGIN_MAX
	check(v.in_margin(v.arena.position + Vector2(4, 4)), "the corner of the room is in the margin")
	check(not v.in_margin(v.arena.get_center()), "the middle of the room is not")

	for i in 40:
		if v.dead:
			break
		if v.resisting():
			v.act_t = 0.0
		else:
			v.invuln_t = 0.0
			v.take_hit(99999, v.global_position + Vector2(10, 0))
		await frames(10)
	check(v.dead, "Verity comes down out of the air")
	for i in 60:
		if main.dialogue_box.visible:
			break
		await frames(10)
	check(main.dialogue_box.visible, "and the Ledger gives something back (verity_outro)")
	main.dialogue_box._close()
	for i in 100:
		if main.objective.done() or main.results_view.visible:
			break
		await frames(10)
	check(main.objective.done() or main.results_view.visible, "beating Verity wins the fight")
	if not main.results_view.visible:
		main._show_results("success")
		await frames(3)
	main._on_results_confirmed()
	await wait_scene(HUB)
	check(Missions.cleared("ch5_verity"), "Verity is cleared")
	check(Betrayal.locked(), "and the betrayal is locked")


# ---------------------------------------------------------------- the new enemies

## A quiet patrol: no other enemies, nothing respawning, allies benched (as in test_chapter4.gd).
func _arena() -> Node:
	Missions.launch(Missions.find("meadow_patrol"))
	var main := await wait_scene(MAIN)
	if main == null:
		return null
	if main.dialogue_box.visible:
		main.dialogue_box._close()
	main.respawn_t = 1e9
	for e in main.entities.get_children():
		if e is Enemy:
			e.queue_free()
	await frames(2)
	for h in main.heroes:
		Status.clear_all(h)
		h.set_meta("status_immune", {})
		if h != main.leader:
			h.set_physics_process(false)
			h.velocity = Vector2.ZERO
			h.knockback = Vector2.ZERO
			h.global_position = main.leader.global_position + Vector2(-120, 0)
	return main


func _spawn(main: Node, kind: String, at: Vector2) -> Enemy:
	var pack: Array = EnemyKinds.spawn(main.entities, at, {}, kind)
	for extra in pack.slice(1):
		extra.queue_free()
	var e: Enemy = pack[0]
	e.global_position = at
	return e


func _physics(n: int) -> void:
	for i in n:
		await tree.physics_frame


func test_kinds_have_their_own_scripts() -> void:
	for kind in KINDS + ["verity_unmade"]:
		var src := FileAccess.get_file_as_string("res://scripts/%s.gd" % kind)
		check(src != "", "%s has a script" % kind)
		check(not "\"!\"" in src, "%s draws its tell through Telegraph" % kind)
		if kind != "copyclerk":  # a Spitter: it inherits the assist
			check("Assists.pace()" in src, "%s honours the enemy speed assist" % kind)
	for kind in KINDS + ["verity"]:
		var entry := {}
		for j in Journal.data().get("codex", []):
			if str(j.get("enemy", "")) == kind:
				entry = j
		check(not entry.is_empty() and str(entry.get("habits", "")) != "" and str(entry.get("weakness", "")) != "", "%s has codex habits and weakness" % kind)
	for kind in KINDS:
		check(EnemyKinds.SCRIPTS.has(kind), "%s is a spawnable script" % kind)
	check_eq(str(EnemyKinds.data()["kinds"]["blackbar"].get("inflict", {}).get("status", "")), "erase", "a Black Bar can Erase")


func test_automaton_shrugs_off_blows_until_it_winds_down() -> void:
	var main := await _arena()
	if main == null:
		return
	var hero: Hero = main.leader
	var a: Automaton = _spawn(main, "automaton", hero.global_position + Vector2(30, 0))
	await frames(2)
	a.target = hero
	a.attack_cd = 0.0
	a._set_state(Enemy.State.CHASE, 0.0)
	for i in 20:
		await tree.physics_frame
		if a.swinging() or a.spinning():
			break
	if not check(a.swinging() or a.spinning(), "in reach: it raises its staff or plants its feet (the tell)"):
		return
	var hp0 := hero.hp
	a.state_t = 0.0
	await _physics(2)
	check(hero.hp < hp0, "the blow lands on whoever stayed in reach (%d -> %d)" % [hp0, hero.hp])
	var st := a.state
	a.invuln_t = 0.0
	var h0 := a.hp
	a.take_hit(20, a.global_position + Vector2(-8, 0))
	var plated := h0 - a.hp
	check(plated < 20, "the plate turns most of a blow (%d of 20)" % plated)
	check(a.state == st or a.state == Automaton.S_REST or a.state == Automaton.S_WOUND, "and it does not flinch")
	a._set_state(Automaton.S_WOUND, Automaton.WOUND_TIME)
	a.invuln_t = 0.0
	a.hp = a.max_hp
	h0 = a.hp
	a.take_hit(20, a.global_position + Vector2(-8, 0))
	check(h0 - a.hp > plated * 2, "wound down, every blow lands in full and more (%d)" % (h0 - a.hp))
	a.hp = a.max_hp
	a._set_state(Enemy.State.CHASE, 0.0)
	a.attacks = Automaton.WIND_EVERY - 1
	a._after_attack()
	check(a.wound_down(), "after its third attack it runs down")


func test_copyclerk_rules_a_line_across_the_hero() -> void:
	var main := await _arena()
	if main == null:
		return
	var hero: Hero = main.leader
	var c: CopyClerk = _spawn(main, "copyclerk", hero.global_position + Vector2(0, -90))
	await frames(2)
	var r := CopyClerk.line_rect(hero.global_position, Vector2.DOWN)
	check(r.size.x > r.size.y, "looking down the screen, the line runs left to right")
	check(CopyClerk.line_rect(hero.global_position, Vector2.RIGHT).size.y > r.size.y, "looking across, it runs up and down")
	c.target = hero
	c.aim = hero.global_position - c.global_position
	c._spit()
	var l := c.last_line
	if not check(l != null and is_instance_valid(l), "the pen rules a line"):
		return
	check(l.rect.has_point(hero.global_position), "through where the hero stands")
	check(l.warn > 0.5, "with time to step off it (%.2f s)" % l.warn)
	var hp0 := hero.hp
	l.t = l.warn + StruckLine.SWEEP + 0.01
	l._hurt()
	check(hero.hp < hp0, "still on the line when the pen strikes: hurt (%d -> %d)" % [hp0, hero.hp])
	hero.global_position += Vector2(0, CopyClerk.LINE_W + 20.0)
	hero.invuln_t = 0.0
	var hp1 := hero.hp
	l._hurt()
	check_eq(hero.hp, hp1, "stepped off: missed")


func test_sealbearer_stamps_the_ring_leaves_wax_and_gets_stuck() -> void:
	var main := await _arena()
	if main == null:
		return
	var hero: Hero = main.leader
	var s: SealBearer = _spawn(main, "sealbearer", hero.global_position + Vector2(40, 0))
	await frames(2)
	s.target = hero
	s.stamp_cd = 0.0
	s._set_state(Enemy.State.CHASE, 0.0)
	for i in 20:
		await tree.physics_frame
		if s.heaving():
			break
	if not check(s.heaving(), "in reach: it heaves the seal up (the tell)"):
		return
	s.invuln_t = 0.0
	s.take_hit(5, s.global_position + Vector2(-8, 0))
	check(s.heaving(), "a hit does not stop the seal coming down")
	var hp0 := hero.hp
	s.state_t = 0.0
	await _physics(2)
	check(hero.hp < hp0, "the stamp lands on whoever stayed in the ring (%d -> %d)" % [hp0, hero.hp])
	check(s.stuck(), "then it is stuck prising the seal out of the floor: the window")
	var pool: Node = null
	for n in main.area.get_children():
		if n is SealBearer.WaxPool:
			pool = n
	if check(pool != null, "the stamp leaves hot wax"):
		hero.global_position = pool.global_position
		await _physics(2)
		check(hero.mire_t > 0.0 and hero.mire_mult < 1.0, "wading through it slows you")
	s.invuln_t = 0.0
	var h0 := s.hp
	s.take_hit(10, s.global_position + Vector2(-8, 0))
	check(h0 - s.hp > 10, "stuck, it takes extra (%d)" % (h0 - s.hp))


func test_sealbearer_ring_misses_whoever_steps_out() -> void:
	var main := await _arena()
	if main == null:
		return
	var hero: Hero = main.leader
	var s: SealBearer = _spawn(main, "sealbearer", hero.global_position + Vector2(40, 0))
	await frames(2)
	s.target = hero
	s.stamp_cd = 0.0
	s._set_state(Enemy.State.CHASE, 0.0)
	for i in 20:
		await tree.physics_frame
		if s.heaving():
			break
	if not check(s.heaving(), "it heaves"):
		return
	s.set_physics_process(false)
	hero.global_position = s.stamp_at + Vector2(0, SealBearer.STAMP_R + 30.0)
	var hp0 := hero.hp
	s._stamp()
	check_eq(hero.hp, hp0, "stepped out of the ring: no stamp")


func test_blackbar_cannot_be_hit_while_it_lines_up_and_opens_after_its_slide() -> void:
	var main := await _arena()
	if main == null:
		return
	var hero: Hero = main.leader
	var b: BlackBar = _spawn(main, "blackbar", hero.global_position + Vector2(60, 0))
	await frames(2)
	b.target = hero
	b._set_state(BlackBar.S_OPEN, 0.0)
	for i in 10:
		await tree.physics_frame
		if b.aiming():
			break
	if not check(b.aiming(), "it lines up on the hero (the tell)"):
		return
	check(b.in_lane(hero.global_position, hero.radius), "its strip runs through the hero")
	check(b.untargetable() and not b.take_hit(20, hero.global_position), "a blow goes through ink while it lines up")
	var hp0 := hero.hp
	b.state_t = 0.0
	for i in 30:
		await tree.physics_frame
		if b.open():
			break
	check(hero.hp < hp0, "the slide strikes whoever stayed in the strip (%d -> %d)" % [hp0, hero.hp])
	check(b.open(), "then its word shows through: the window")
	b.invuln_t = 0.0
	check(b.take_hit(5, b.global_position + Vector2(-8, 0)), "and it can be hit")


func test_blackbar_strip_misses_whoever_steps_aside() -> void:
	var main := await _arena()
	if main == null:
		return
	var hero: Hero = main.leader
	var b: BlackBar = _spawn(main, "blackbar", hero.global_position + Vector2(60, 0))
	await frames(2)
	b.target = hero
	b._set_state(BlackBar.S_OPEN, 0.0)
	for i in 10:
		await tree.physics_frame
		if b.aiming():
			break
	if not check(b.aiming(), "it lines up"):
		return
	b.set_physics_process(false)
	hero.global_position += b.lane_dir.orthogonal() * (BlackBar.STRIP_W + 20.0)
	check(not b.in_lane(hero.global_position, hero.radius), "a step to the side is out of the strip")
	var hp0 := hero.hp
	b.global_position = b.lane_from + b.lane_dir * b.lane_len
	b._strike()
	check_eq(hero.hp, hp0, "stepped aside: no strike")


## The title's "Chapter 5" test shortcut lands in town with the summons waiting (for playtesting the chapter).
func test_title_shortcut_starts_chapter5() -> void:
	var title := await goto("res://scenes/title.tscn", 10)
	if title == null:
		return
	title._on_choice("ch5_test")
	var hub := await wait_scene(HUB)
	if hub == null:
		return
	for i in 30:
		if hub.dialogue_box.visible:
			break
		await frames(2)
	check(hub.dialogue_box.visible and hub.story_beat.get("talk", "") == "ch5_summons", "the summons plays")
	check(Progress.level("odile") >= 10, "the bench is levelled too")
