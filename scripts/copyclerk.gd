class_name CopyClerk
extends Spitter
## Copy-Clerk (issue #31, Chapter 5): a clerk of Ledsham who went on copying after the white got into the ink. Whatever
## it copies out, it also corrects.
## Pattern: hangs back like a Spitter (keep-away and strafing), and instead of spitting it points its pen: a ruled line
## (a StruckLine, the Auditor's kind, short and quick) appears across the floor through where its target stands, laid
## across the way the clerk is looking, and after LINE_WARN the pen strikes it through. Anyone still on the line is
## hurt and can be Erased for a while (data/enemies.json "inflict"). A hit while it rules spoils the line (Spitter's
## stagger). Step off the line, forwards or back, and close in between lines.

const LINE_LEN := 92.0
const LINE_W := 14.0
const LINE_WARN := 0.95
const LINE_LAST := 1.3
const INK := Color("15101a")

var last_line: StruckLine = null


func _ready() -> void:
	art_id = "copyclerk"
	super._ready()


## The pen strikes: a short ruled line across where the target is standing.
func _spit() -> void:
	var at := global_position + (aim if aim.length() > 0.1 else facing * 60.0)
	if target != null and not target.dead:
		at = target.global_position
	elif goal != null and is_instance_valid(goal):
		at = goal.global_position
	var l := StruckLine.new()
	l.rect = line_rect(at, aim if aim.length() > 0.1 else facing)
	l.warn = LINE_WARN
	l.last = LINE_LAST
	l.damage = roundi(damage * hit_mult())
	l.kind = Journal.kind_of(self)
	var scene := get_tree().current_scene
	var floor_node: Node = scene.get("area") if scene != null and scene.get("area") != null else get_parent()
	floor_node.add_child(l)
	last_line = l
	if target == null and goal != null and is_instance_valid(goal):
		goal.nibble(damage)  # a Defense wardstone cannot step off the line
	Audio.sfx("swing", 0.7, -8.0, tr("A copy-clerk rules a line"))


## The line goes across the way the clerk looks at it: a hero walking straight at the clerk steps over it.
static func line_rect(at: Vector2, look: Vector2) -> Rect2:
	if absf(look.x) < absf(look.y):  # looking up or down the screen: the line runs left to right
		return Rect2(at.x - LINE_LEN / 2.0, at.y - LINE_W / 2.0, LINE_LEN, LINE_W)
	return Rect2(at.x - LINE_W / 2.0, at.y - LINE_LEN / 2.0, LINE_W, LINE_LEN)


func ruling() -> bool:
	return state == State.WINDUP and dying_t < 0.0


func _draw_overlay() -> void:
	super._draw_overlay()
	if dying_t < 0.0 and state == State.WINDUP:  # the pen held out, nib down
		var d := aim.normalized() if aim.length() > 0.1 else facing
		overlay.draw_line(Vector2(0, -12), Vector2(0, -12) + d * 9.0, INK, 1.5)
		overlay.draw_circle(Vector2(0, -12) + d * 10.0, 1.2, INK)
