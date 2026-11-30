extends RefCounted
## The late economy for Chapters 4 to 6 (issue #258): the Hollowmark Chronicle.
##
## - Empire.sinks gains "chronicle": {"volumes", "job"}. Old saves start with no volumes and nothing being
##   written; the Chronicle opens on its own once the story is past Chapter 3 and the Command Table is at level 3.
## - Nothing else needs a step: the ranked chapter studies are research ranks (already saved), deeper Ink lessons
##   follow the open regions, and the Forge's Ink costs are data.


static func migrate(save: Dictionary) -> Dictionary:
	var empire: Dictionary = save.get("empire", {})
	if empire.is_empty():
		return save
	var sinks = empire.get("sinks", {})
	if typeof(sinks) != TYPE_DICTIONARY:
		return save  # Sinks.from_save builds a fresh one, Chronicle included
	if typeof(sinks.get("chronicle")) != TYPE_DICTIONARY:
		sinks["chronicle"] = {"volumes": 0, "job": {}}
	empire["sinks"] = sinks
	return save
