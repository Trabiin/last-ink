extends RefCounted
## Chapter 5 (issue #31): the Lower Chancery became a faction with land.
##
## - Ledgerside (province "ledgerside") belongs to the Lower Chancery, the clerks who walked out of the Concord's offices.
##   Old saves have it as Concord land; it gets its new owner unless the player already holds it or the Blank has it.
## - The spire region opens with Chapter 5's first beat (ch5_summons, then: open_region:spire), so nothing is opened
##   here: an old campaign past the end of Chapter 4 sees that beat on its next visit to town.
## Standing with the new faction needs nothing here: factions missing from a save start at their "start".

const OWNERS := {"ledgerside": "chancery"}


static func migrate(save: Dictionary) -> Dictionary:
	var empire: Dictionary = save.get("empire", {})
	if empire.is_empty():
		return save
	var provinces = empire.get("provinces", [])
	if typeof(provinces) == TYPE_ARRAY:
		for p in provinces:
			if typeof(p) == TYPE_DICTIONARY and OWNERS.has(str(p.get("id", ""))) and not str(p.get("owner", "")) in ["you", "erased"]:
				p["owner"] = OWNERS[str(p["id"])]
	return save
