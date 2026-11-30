class_name SaveTransfer
extends Node
## Moving saves between the web, desktop, itch, Steam and demo builds (issue #251, docs/SAVES.md).
##
## Every save/load slot list (Saves.slot_items) ends with:
##   "Copy save to file"   pick a slot; the web build downloads it, desktop asks where to put it
##                         (or writes it to Downloads when the system has no file dialog).
##   "Load save from file" (load lists only) the web build opens the browser's file picker; desktop
##                         lists saves found in Downloads, Documents and the desktop, plus "Browse".
##                         The file is checked like any slot (format, migrations, newer builds),
##                         then the player picks the slot it goes into.
##   "Open save folder"    desktop only: the folder with the slot files, for copying by hand.
##
## Scenes pass every slot-menu choice to handle() first. The submenus reuse the same InkMenu, and
## "Back" (or Esc) in them returns to the slot list, so no scene needs to know about them.

const PREFIX := "xfer:"
## File names "Load save from file" lists on desktop (browsers add " (1)" to repeats, which still matches).
const FOUND_PREFIXES := ["last-ink-save", "save_"]
const FOUND_MAX := 8
const JSON_FILTER := ["*.json"]  # file dialog filter

var menu: InkMenu
var for_saving := false
var base_title := ""
## Checked text of a file waiting for the player to pick its slot.
var pending_text := ""
var _web_cb: Variant = null  # JavaScriptObject: kept alive while the browser's picker is open
var _web_cancel_cb: Variant = null


## Items appended to a slot list. `saves` is the Saves autoload.
static func items(p_for_saving: bool, saves: Node) -> Array:
	var out := []
	var any: bool = not saves.good_slots().is_empty()
	out.append({"id": PREFIX + "export", "label": Loc.t("Copy save to file"), "for_saving": p_for_saving, "enabled": any,
		"note": Loc.t("(no saves yet)"), "detail": Loc.t("to carry it to the web, desktop or Steam version")})
	if not p_for_saving:
		out.append({"id": PREFIX + "import", "label": Loc.t("Load save from file"), "for_saving": p_for_saving,
			"detail": Loc.t("a save copied from another computer or version")})
	if DisplaySettings.is_desktop():
		out.append({"id": PREFIX + "folder", "label": Loc.t("Open save folder"), "for_saving": p_for_saving,
			"detail": short_path(ProjectSettings.globalize_path(saves.dir))})
	return out


## Handles a choice from a slot menu. True when it was a save-file choice (the scene does nothing more).
static func handle(m: InkMenu, id: String) -> bool:
	var t := of(m)
	if id == "cancel" and t.in_submenu():
		t.back_to_slots()
		return true
	if not id.begins_with(PREFIX):
		return false
	t.act(id.trim_prefix(PREFIX))
	return true


## The helper attached to a menu (made on first use).
static func of(m: InkMenu) -> SaveTransfer:
	for c in m.get_children():
		if c is SaveTransfer:
			return c
	var t := SaveTransfer.new()
	t.name = "SaveTransfer"  # no-tr: node name
	t.menu = m
	t.process_mode = Node.PROCESS_MODE_ALWAYS  # slot menus are open while the game is paused
	m.add_child(t)
	return t


static func short_path(p: String) -> String:
	var home := OS.get_environment("USERPROFILE" if OS.get_name() == "Windows" else "HOME")
	if home != "" and p.begins_with(home):
		p = "~" + p.substr(home.length())
	return p.trim_suffix("/")


func in_submenu() -> bool:
	return menu.items.any(func(it): return it.get("id", "") == PREFIX + "back")


func act(what: String) -> void:
	if not in_submenu():
		base_title = menu.title
		for it in menu.items:
			if str(it.get("id", "")).begins_with(PREFIX):
				for_saving = bool(it.get("for_saving", false))
				break
	if what == "back":
		back_to_slots()
	elif what == "export":
		_export_menu()
	elif what.begins_with("export:"):
		export_slot(what.trim_prefix("export:"))
	elif what == "import":
		_import_start()
	elif what == "browse":
		_browse_for_import()
	elif what.begins_with("found:"):
		_read_file(what.trim_prefix("found:"))
	elif what.begins_with("into:"):
		_import_into(what.trim_prefix("into:"))
	elif what == "folder":
		_open_folder()


## Shows the scene's slot list again, with a note under the title. `pick` selects that slot.
func back_to_slots(note := "", pick := "") -> void:
	pending_text = ""
	if base_title == "":
		base_title = tr("Save to which slot?") if for_saving else tr("Load which save?")
	menu.setup(base_title, Saves.slot_items(for_saving), note)
	if pick != "":
		var i := menu.items.map(func(it): return it.get("id", "")).find(pick)
		if i >= 0:
			menu.selected = i
			menu.queue_redraw()


func _back_item() -> Dictionary:
	return {"id": PREFIX + "back", "label": tr("Back")}


# ---------------------------------------------------------------- copy save to file

func _export_menu() -> void:
	var list := []
	for s in Saves.SLOTS:
		if Saves.exists(s):
			list.append({"id": PREFIX + "export:" + s, "label": Saves.slot_label(s), "detail": Saves.describe(s)})
	list.append(_back_item())
	var where := tr("Your browser downloads it as a file.") if OS.has_feature("web") else tr("You choose where the file goes.")
	menu.setup(tr("Copy which save to a file?"), list, where)


## Writes a slot to a file the player can carry: a download on the web, a file dialog on desktop.
func export_slot(slot: String) -> void:
	var text := Saves.export_text(slot)
	if text == "":
		back_to_slots(tr("That slot has no save to copy."))
		return
	var name := Saves.export_name(slot)
	if OS.has_feature("web"):
		JavaScriptBridge.download_buffer(text.to_utf8_buffer(), name, "application/json")
		back_to_slots(tr("Downloaded %s. Load it with \"Load save from file\" in any version of Last Ink.") % name)
		return
	if DisplayServer.has_feature(DisplayServer.FEATURE_NATIVE_DIALOG_FILE):
		var err := DisplayServer.file_dialog_show(tr("Copy save to file"), default_folder(), name, false,
			DisplayServer.FILE_DIALOG_MODE_SAVE_FILE, PackedStringArray(JSON_FILTER),
			func(ok: bool, paths: PackedStringArray, _filter: int): _export_chosen(text, ok, paths))
		if err == OK:
			return
	_export_chosen(text, true, PackedStringArray([default_folder().path_join(name)]))  # no dialog here (some Linux setups, the Deck)


func _export_chosen(text: String, ok: bool, paths: PackedStringArray) -> void:
	if not ok or paths.is_empty():
		back_to_slots()
		return
	var path := paths[0]
	if not path.to_lower().ends_with(".json"):
		path += ".json"
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		back_to_slots(tr("Could not write %s.") % short_path(path))
		return
	f.store_string(text)
	f.close()
	back_to_slots(tr("Copied to %s. Load it with \"Load save from file\" in any version of Last Ink.") % short_path(path))


## Where files go and are looked for first: Downloads, else Documents, else home.
static func default_folder() -> String:
	for d in [OS.SYSTEM_DIR_DOWNLOADS, OS.SYSTEM_DIR_DOCUMENTS]:
		var p := OS.get_system_dir(d)
		if p != "" and DirAccess.dir_exists_absolute(p):
			return p
	return OS.get_environment("USERPROFILE" if OS.get_name() == "Windows" else "HOME")


# ---------------------------------------------------------------- load save from file

func _import_start() -> void:
	if OS.has_feature("web"):
		_web_pick()
		return
	var list := []
	if DisplayServer.has_feature(DisplayServer.FEATURE_NATIVE_DIALOG_FILE):
		list.append({"id": PREFIX + "browse", "label": tr("Browse..."), "detail": tr("pick the file yourself")})
	for path in found_saves():
		list.append({"id": PREFIX + "found:" + path, "label": path.get_file(),
			"detail": tr("in %s") % short_path(path.get_base_dir())})
	list.append(_back_item())
	var note := "" if list.size() > 1 else tr("No save files found in Downloads, Documents or on the desktop. Put the file in one of those, or copy it into the save folder by hand.")
	menu.setup(tr("Load which file?"), list, note)


## Save files in the usual places (Downloads, Documents, desktop), newest first.
static func found_saves() -> Array:
	var seen := {}
	var out := []
	for d in [OS.SYSTEM_DIR_DOWNLOADS, OS.SYSTEM_DIR_DOCUMENTS, OS.SYSTEM_DIR_DESKTOP]:
		var dir := OS.get_system_dir(d)
		if dir == "" or seen.has(dir) or not DirAccess.dir_exists_absolute(dir):
			continue
		seen[dir] = true
		for f in DirAccess.get_files_at(dir):
			var low := f.to_lower()
			if low.ends_with(".json") and FOUND_PREFIXES.any(func(p): return low.begins_with(p)):
				out.append(dir.path_join(f))
	out.sort_custom(func(a, b): return FileAccess.get_modified_time(a) > FileAccess.get_modified_time(b))
	return out.slice(0, FOUND_MAX)


func _browse_for_import() -> void:
	var err := DisplayServer.file_dialog_show(tr("Load save from file"), default_folder(), "", false,
		DisplayServer.FILE_DIALOG_MODE_OPEN_FILE, PackedStringArray(JSON_FILTER),
		func(ok: bool, paths: PackedStringArray, _filter: int):
			if ok and not paths.is_empty():
				_read_file(paths[0]))
	if err != OK:
		menu.subtitle = tr("This system has no file dialog. Put the file in Downloads and it is listed here.")
		menu.queue_redraw()


func _read_file(path: String) -> void:
	if not FileAccess.file_exists(path):
		back_to_slots(tr("Could not open %s.") % short_path(path))
		return
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null or f.get_length() > Saves.IMPORT_MAX_BYTES:
		back_to_slots(tr("That file is far too big to be a Last Ink save.") if f != null else tr("Could not open %s.") % short_path(path))
		return
	received(f.get_as_text())


## The browser's own file picker; the file's text comes back through a JavaScript callback.
func _web_pick() -> void:
	_web_cb = JavaScriptBridge.create_callback(func(args: Array): received(str(args[0]) if args.size() > 0 else ""))
	_web_cancel_cb = JavaScriptBridge.create_callback(func(_args: Array): back_to_slots())
	var win = JavaScriptBridge.get_interface("window")
	win.__lastInkImportDone = _web_cb
	win.__lastInkImportCancel = _web_cancel_cb
	JavaScriptBridge.eval("""(function(){var i=document.createElement('input');i.type='file';i.accept='.json,application/json';
		i.addEventListener('cancel',function(){window.__lastInkImportCancel();});
		i.onchange=function(){var f=i.files&&i.files[0];if(!f){window.__lastInkImportCancel();return;}
		if(f.size>%d){window.__lastInkImportDone('');return;}
		var r=new FileReader();r.onload=function(){window.__lastInkImportDone(String(r.result));};
		r.onerror=function(){window.__lastInkImportDone('');};r.readAsText(f);};i.click();})()""" % Saves.IMPORT_MAX_BYTES, true)
	menu.setup(tr("Load save from file"), [_back_item()], tr("Pick the save file in your browser's window."))


## A file's text arrived (from any platform): check it, then ask which slot it goes into.
func received(text: String) -> void:
	var c: Dictionary = Saves.check_import(text)
	if not c["ok"]:
		back_to_slots(c["error"])
		return
	pending_text = text
	var list := []
	for s in Saves.SLOTS:
		if s == "auto":
			continue
		var has: bool = Saves.inspect(s)["status"] != Saves.EMPTY
		list.append({"id": PREFIX + "into:" + s, "label": Saves.slot_label(s),
			"detail": (tr("replaces: %s") % Saves.describe(s)) if has else tr("(empty)")})
	list.append(_back_item())
	var about := Saves.describe_data(c["data"])
	if not (c["migrated"] as Array).is_empty():
		about += "\n" + tr("From an older version: it is brought up to date when you load it.")
	menu.setup(tr("Put this save in which slot?"), list, about)
	menu.selected = _first_empty(list)
	menu.queue_redraw()


func _first_empty(list: Array) -> int:
	for i in list.size():
		if str(list[i].get("detail", "")) == tr("(empty)"):
			return i
	return 0


func _import_into(slot: String) -> void:
	var text := pending_text
	if text == "":
		back_to_slots()
		return
	var r: Dictionary = Saves.import_to(slot, text)
	if not r["ok"]:
		back_to_slots(r["error"])
		return
	var note := tr("Loaded the file into %s.") % Saves.slot_label(slot)
	if r["kept"] != "":
		note += " " + tr("The save that was there is kept as %s.") % str(r["kept"]).get_file()
	if for_saving:
		note += " " + tr("Pick Load game to play it.")
	back_to_slots(note, slot)


# ---------------------------------------------------------------- open save folder

func _open_folder() -> void:
	var path := ProjectSettings.globalize_path(Saves.dir)
	if OS.shell_show_in_file_manager(path) != OK and OS.shell_open(path) != OK:
		back_to_slots(tr("Could not open it. The saves are in %s") % short_path(path))
		return
	back_to_slots(tr("Opened %s") % short_path(path))
