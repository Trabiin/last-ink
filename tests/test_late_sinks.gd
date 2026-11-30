extends "res://tests/test_case.gd"
## The late economy for Chapters 4 to 6 (issue #258, scripts/sinks.gd): ranked chapter studies, Ink at the
## Forge for tiers 4 to 6, deeper Ink lessons once the Coast and the Spire open, and the Hollowmark Chronicle,
## plus a guard rail that the 150-day economy sim's late game does not pile up.

const Bot := preload("res://tools/balance_bot.gd")


func _staff(bid: String) -> String:
	for id in Empire.roster_ids():
		if Empire.role_of(id) == "idle" and not Empire.recruit(id).get("locked_party", false) and Empire.assign(id, "staff", bid):
			return id
	return ""


## A campaign just past Chapter 3 with a level 3 Command Table: where the Chronicle opens.
func _after_chapter3() -> void:
	Empire.reset()
	Dialogue.mark_seen("talk:ch3_end")
	Empire.buildings["command_table"] = 3
	Empire.res["gilt"] = 5000
	Empire.res["ink"] = 500
	Empire.res["insight"] = 500


func test_every_chapter_branch_has_a_ranked_study() -> void:
	var branches := {}
	for id in Empire.research_ids():
		var n := Empire.research_node(id)
		if Empire.research_max_rank(id) > 1:
			branches[str(n.get("branch", ""))] = id
	for b in ["abbey", "causeway", "coast", "spire"]:
		if not check(branches.has(b), "the %s branch has a study with ranks" % b):
			continue
		var id: String = branches[b]
		check(int(Empire.research_cost(id).get("ink", 0)) > 0, "%s costs Ink as well as Insight" % id)
		check(not (Empire.research_node(id).get("mods", {}) as Dictionary).is_empty(), "%s does something each rank" % id)


func test_late_forge_tiers_cost_ink() -> void:
	var by_tier := {}
	for r in Armory.all_recipes():
		if r["kind"] == "weapon":
			by_tier[int(r["tier"])] = int(r.get("ink", 0))
	check_eq(int(by_tier.get(3, -1)), 0, "tier 3 weapons need no Ink")
	check(int(by_tier.get(4, 0)) > 0 and int(by_tier.get(5, 0)) > int(by_tier[4]) and int(by_tier.get(6, 0)) > int(by_tier[5]), "tiers 4 to 6 cost more Ink each (%s)" % str(by_tier))
	# The bench refuses a job it can't quench, and takes the Ink when it starts one.
	Empire.reset()
	Empire.buildings["forge"] = 2
	_staff("forge")
	var r := {}
	for x in Armory.all_recipes():
		if x["kind"] == "weapon" and int(x["tier"]) == 4 and x["hero"] == "ash":
			r = x
	if not check(not r.is_empty(), "Ash has a tier 4 weapon upgrade"):
		return
	Empire.open_region("abbey", true)
	for k in r["mats"]:
		Armory.add_mat(k, int(r["mats"][k]))
	Progress.add_item(r["from"])
	Empire.res["gilt"] = 1000
	Empire.res["ink"] = int(r["ink"]) - 1
	check_eq(Armory.craft_blocker(r), "not enough Ink", "no Ink, no tier 4")
	Empire.res["ink"] = int(r["ink"]) + 5
	check_eq(Armory.craft_blocker(r), "", "with the Ink it can start")
	check(Armory.start(r), "the job starts")
	check_eq(int(Empire.res["ink"]), 5, "and the Ink is spent")


func test_ink_lessons_go_deeper_with_the_coast_and_the_spire() -> void:
	Empire.reset()
	Empire.missions_cleared.append(Sinks.FEAST_UNLOCK)
	Empire.buildings["scriptorium"] = 2
	_staff("scriptorium")
	check_eq(Sinks.lesson_cap(), Sinks.LESSON_CAP, "lessons stop at level %d at first" % Sinks.LESSON_CAP)
	var bench := ""
	for id in Empire.recruit_data:
		if Empire.recruit_data[id].get("tier", "") == "field" and not Empire.recruits.has(id) and not Skills.colors_of(id).is_empty():
			bench = id
			break
	if not check(bench != "", "a field hero to teach"):
		return
	Empire.recruits[bench] = {"role": "idle", "target": "", "injured": 0}
	for c in Skills.colors_of(bench):  # every colour already at the old cap
		var s := Skills._ink(bench, c)
		s["level"] = Sinks.LESSON_CAP
		s["xp"] = 0
	check(not Sinks.lesson_pupils().any(func(p): return p[0] == bench), "nothing left to teach at level %d" % Sinks.LESSON_CAP)
	Empire.open_region("coast", true)
	check_eq(Sinks.lesson_cap(), 4, "the Coast opens level 4 lessons")
	var mine := Sinks.lesson_pupils().filter(func(p): return p[0] == bench)
	if not check(not mine.is_empty(), "the bench is taught again"):
		return
	check_eq(Sinks.lesson_ink(bench, mine[0][1]), Sinks.LESSON_INK_DEEP, "a deep lesson costs more Ink")
	Empire.res["ink"] = Sinks.LESSON_FLOOR + Sinks.LESSON_INK_DEEP - 1
	check(not Sinks.lesson_pupils(true).any(func(p): return p[0] == bench), "lessons still leave the floor alone")
	Empire.open_region("spire", true)
	check_eq(Sinks.lesson_cap(), mini(5, Skills.ink_max()), "the Spire opens level 5")
	check(Sinks.lessons_text().contains("Deep lessons"), "the Scriptorium says so")


func test_the_chronicle_opens_after_chapter_3() -> void:
	Empire.reset()
	Empire.buildings["command_table"] = 3
	Empire.res["gilt"] = 5000
	Empire.res["ink"] = 500
	Empire.res["insight"] = 500
	check(not Sinks.chronicle_open(), "not before Chapter 3 ends")
	check(Sinks.chronicle_blocker() != "", "and it says why")
	Dialogue.mark_seen("talk:ch3_end")
	check(Sinks.chronicle_open(), "open once Chapter 3 is over")
	Empire.buildings["command_table"] = 2
	check(Sinks.chronicle_blocker().contains("Command Table"), "it needs the Command Table at level 3")
	Empire.buildings["command_table"] = 3
	check_eq(Sinks.chronicle_blocker(), "", "then a volume can be written")


func test_a_volume_costs_takes_days_and_brings_renown_and_a_boon() -> void:
	_after_chapter3()
	var cost := Sinks.chronicle_cost()
	for k in ["gilt", "ink", "insight"]:
		check(int(cost.get(k, 0)) > 0, "a volume costs %s" % k)
	var dmg := Empire.research_mod("damage")
	var hp := Empire.research_mod("hp")
	var renown := int(Empire.res["renown"])
	var gilt := int(Empire.res["gilt"])
	check(Sinks.start_volume(), "the first volume is commissioned")
	check_eq(int(Empire.res["gilt"]), gilt - int(cost["gilt"]), "paid up front")
	check(Sinks.chronicle_blocker().contains("being written"), "one volume at a time")
	check(not Sinks.start_volume(), "a second one waits")
	for i in Sinks.chronicle_days() - 1:
		Empire.day += 1
		Sinks.chronicle_dawn()
	check_eq(Sinks.chronicle_volumes(), 0, "not bound before its days are up")
	Empire.day += 1
	Sinks.chronicle_dawn()
	check_eq(Sinks.chronicle_volumes(), 1, "bound at the dawn it is due")
	check_eq(int(Empire.res["renown"]), renown + int(Sinks.chronicle_data()["renown"]), "Renown for the town")
	var first := Sinks.chronicle_book(0)
	for key in first["mods"]:
		check(Empire.research_mod(key) > (dmg if key == "damage" else (hp if key == "hp" else 0.0)) - 0.0001, "the first book's boon counts (%s)" % key)
		check(Empire.research_mod_sources(key).any(func(s): return s[0] == first["name"]), "and is named where the number is explained")
	check(int(Sinks.chronicle_cost()["gilt"]) > int(cost["gilt"]), "the next volume costs more")


func test_volumes_cycle_the_books_and_each_boon_has_a_cap() -> void:
	_after_chapter3()
	var books: Array = Sinks.chronicle_data()["books"]
	check(books.size() >= 3, "several books to fill")
	Sinks.chronicle()["volumes"] = books.size()
	for b in books:
		check_eq(Sinks.chronicle_count(b["id"]), 1, "one volume of %s after one round" % b["id"])
	var walls: Dictionary = books[0]
	Sinks.chronicle()["volumes"] = books.size() * (int(walls["cap"]) + 2)
	check(not Sinks.chronicle_adds(walls), "%s stops growing at its cap" % walls["id"])
	var key: String = walls["mods"].keys()[0]
	var total := 0.0
	for s in Sinks.chronicle_mod_sources(key):
		if s[0] == walls["name"]:
			total = float(s[1])
	check(is_equal_approx(total, float(walls["mods"][key]) * int(walls["cap"])), "its boon is capped (%s)" % total)
	check(Sinks.chronicle_next_text() != "", "the preview still reads")


func test_the_chronicle_costs_more_in_later_chapters() -> void:
	_after_chapter3()
	var base := int(Sinks.chronicle_cost()["gilt"])
	Empire.open_region("coast", true)
	check(int(Sinks.chronicle_cost()["gilt"]) > base, "Chapter 4 raises the price")


func test_copyists_bring_a_volume_forward() -> void:
	_after_chapter3()
	check(Sinks.chronicle_hurry_blocker() != "", "nothing to hurry")
	check(Sinks.start_volume(), "a volume starts")
	var finish := float(Sinks.chronicle_job()["finish"])
	var gilt := int(Empire.res["gilt"])
	var cost := Sinks.chronicle_hurry_cost()
	check(Sinks.chronicle_hurry(), "more copyists")
	check(is_equal_approx(float(Sinks.chronicle_job()["finish"]), finish - 1.0), "a dawn sooner")
	check_eq(int(Empire.res["gilt"]), gilt - int(cost["gilt"]), "for Gilt")
	while Sinks.chronicle_hurry():
		pass
	check(float(Sinks.chronicle_job()["finish"]) >= Empire.day + 1, "never sooner than the next dawn")


func test_the_chronicle_survives_a_save() -> void:
	_after_chapter3()
	Sinks.start_volume()
	Sinks.chronicle()["volumes"] = 3
	var finish := float(Sinks.chronicle_job()["finish"])
	var d: Dictionary = JSON.parse_string(JSON.stringify(Empire.to_dict()))
	Empire.from_dict(d)
	check_eq(Sinks.chronicle_volumes(), 3, "volumes are kept")
	check(is_equal_approx(float(Sinks.chronicle_job().get("finish", -1.0)), finish), "the volume being written is kept")
	(d["sinks"] as Dictionary).erase("chronicle")
	Empire.from_dict(d)
	check_eq(Sinks.chronicle_volumes(), 0, "an older save starts with no volumes")
	check(Sinks.chronicle_job().is_empty(), "and nothing being written")


func test_old_saves_get_an_empty_chronicle() -> void:
	var text := FileAccess.get_file_as_string("res://tests/fixtures/saves/20261130_chronicle__table_day78_after_ch3.json")
	var r: Dictionary = Saves.parse(text)
	if not check_eq(r["status"], Saves.GOOD, "save from before the Chronicle reads"):
		return
	var e: Dictionary = r["data"]["empire"]
	check_eq(e["sinks"].get("chronicle", {}), {"volumes": 0, "job": {}}, "the step adds an empty Chronicle")
	check_eq(int(e["sinks"].get("feast_day", 0)), -99, "and leaves the rest of the late economy alone")
	Empire.from_dict(e)
	check_eq(Sinks.chronicle_volumes(), 0, "no volumes bound")
	check(Sinks.chronicle_job().is_empty(), "nothing being written")


func test_buildings_screen_lists_the_chronicle_once_it_opens() -> void:
	Empire.reset()
	var view = load("res://scripts/buildings_view.gd").new()
	check(not view._rows().any(func(r): return r["kind"] == "chronicle"), "no Chronicle row before Chapter 3 ends")
	_after_chapter3()
	var rows: Array = view._rows()
	var i := -1
	for j in rows.size():
		if rows[j]["kind"] == "chronicle":
			i = j
	if not check(i >= 0, "a Chronicle row after it"):
		view.free()
		return
	view.sel = i
	var acts: Array = view._actions()
	check(acts.size() == 1 and acts[0]["kind"] == "chronicle" and acts[0]["enabled"], "one action: write the next volume")
	check(str(acts[0]["label"]).contains("Insight"), "its cost shows the Insight too (%s)" % acts[0]["label"])
	view._do(acts[0])
	check(not Sinks.chronicle_job().is_empty(), "choosing it starts the volume")
	acts = view._actions()
	check(acts.size() == 1 and acts[0]["kind"] == "chronicle_hurry", "then the copyists can be hurried")
	check(str(view._row_status(rows[i])[0]).contains("left"), "the row shows the time left")
	view.free()


## The 150-day economy sim's guard rail (docs/ECONOMY.md): a steady player well past the written story
## still has something to spend Insight and Ink on.
func test_late_game_does_not_pile_up() -> void:
	var bot = Bot.new("steady")
	seed(1000)
	bot.start()
	Empire.rng.seed = 1000
	for d in 120:
		bot.play_day()
	var last: Dictionary = bot.log[-1]
	check(last["hollowmark"], "Hollowmark stands")
	check(Dialogue.is_seen("talk:ch4_tide"), "the bot reaches Chapter 4")
	check(last["insight"] <= 150, "Insight is spent (%d)" % last["insight"])
	check(last["ink"] <= 120, "Ink is spent (%d)" % last["ink"])
	check(last["gilt"] <= 1500, "Gilt is spent (%d)" % last["gilt"])
