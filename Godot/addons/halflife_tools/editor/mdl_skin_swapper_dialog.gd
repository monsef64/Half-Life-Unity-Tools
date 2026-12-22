@tool
class_name MdlSkinSwapperDialog
extends AcceptDialog

## Editor dialog under Project > Tools > Half-Life Tools > Skin Swapper... for
## configuring MdlPlayerSkinSwapper on a Player Root, batch-importing Half-Life
## player skin .mdl files, and swapping character skins without breaking bones.

signal open_settings_requested

var _target_edit: LineEdit
var _target_node: Node3D = null
var _attach_btn: Button
var _active_label: Label
var _source_folder_edit: LineEdit
var _output_dir_edit: LineEdit
var _import_btn: Button
var _list: ItemList
var _prev_btn: Button
var _next_btn: Button
var _clear_btn: Button
var _swap_btn: Button
var _remove_btn: Button
var _status_label: Label
var _file_dialog: EditorFileDialog


func _init() -> void:
	title = "Half-Life Tools — Skin Swapper"
	min_size = Vector2i(560, 540)
	ok_button_text = "Close"
	dialog_hide_on_ok = false
	_build_ui()


func _build_ui() -> void:
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(520, 480)
	add_child(scroll)

	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 6)
	scroll.add_child(vb)

	var info := Label.new()
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.text = "Attaches and configures MdlPlayerSkinSwapper on your Player Root.\nSwaps meshes and materials while rebinding skinning indices by bone name to the live Skeleton3D so bones, animations, and p_weapons never break."
	vb.add_child(info)

	vb.add_child(HSeparator.new())
	vb.add_child(_make_header("Target Player (Root or PlayerModel)"))

	var target_row := HBoxContainer.new()
	vb.add_child(target_row)
	_target_edit = LineEdit.new()
	_target_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_target_edit.placeholder_text = "Node path of the Player Root (or use selected)"
	target_row.add_child(_target_edit)
	var use_sel_btn := Button.new()
	use_sel_btn.text = "Use Selected"
	use_sel_btn.pressed.connect(_on_use_selected_pressed)
	target_row.add_child(use_sel_btn)

	_attach_btn = Button.new()
	_attach_btn.text = "Attach MdlPlayerSkinSwapper Script to Target"
	_attach_btn.pressed.connect(_on_attach_pressed)
	vb.add_child(_attach_btn)

	_active_label = Label.new()
	_active_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(_active_label)

	vb.add_child(HSeparator.new())
	vb.add_child(_make_header("Batch Import Player Skins (.mdl Folder)"))

	var src_row := HBoxContainer.new()
	vb.add_child(src_row)
	_source_folder_edit = LineEdit.new()
	_source_folder_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_source_folder_edit.placeholder_text = "e.g. .../Half-Life/valve/models/player"
	src_row.add_child(_source_folder_edit)
	var browse_src_btn := Button.new()
	browse_src_btn.text = "Browse..."
	browse_src_btn.pressed.connect(_on_browse_source_pressed)
	src_row.add_child(browse_src_btn)

	var out_row := HBoxContainer.new()
	vb.add_child(out_row)
	_output_dir_edit = LineEdit.new()
	_output_dir_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_output_dir_edit.text = "res://half_life_models/PlayerSkins"
	out_row.add_child(_output_dir_edit)
	var browse_out_btn := Button.new()
	browse_out_btn.text = "Browse..."
	browse_out_btn.pressed.connect(_on_browse_output_pressed)
	out_row.add_child(browse_out_btn)

	_import_btn = Button.new()
	_import_btn.text = "Import All Skin .mdl Files from Folder & Add to Swapper"
	_import_btn.pressed.connect(_on_import_folder_pressed)
	vb.add_child(_import_btn)

	vb.add_child(HSeparator.new())
	vb.add_child(_make_header("Registered Skin Prefabs (drag .tscn / .mdl here)"))

	var nav_row := HBoxContainer.new()
	vb.add_child(nav_row)
	_prev_btn = Button.new()
	_prev_btn.text = "< Previous"
	_prev_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_prev_btn.pressed.connect(_on_previous_pressed)
	nav_row.add_child(_prev_btn)
	_next_btn = Button.new()
	_next_btn.text = "Next >"
	_next_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_next_btn.pressed.connect(_on_next_pressed)
	nav_row.add_child(_next_btn)
	_clear_btn = Button.new()
	_clear_btn.text = "Clear List"
	_clear_btn.pressed.connect(_on_clear_pressed)
	nav_row.add_child(_clear_btn)

	_list = ItemList.new()
	_list.custom_minimum_size = Vector2(0, 160)
	_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list.item_activated.connect(func(index: int) -> void: _swap_at(index))
	vb.add_child(_list)

	var swap_row := HBoxContainer.new()
	vb.add_child(swap_row)
	_swap_btn = Button.new()
	_swap_btn.text = "Swap to Selected"
	_swap_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_swap_btn.pressed.connect(_on_swap_pressed)
	swap_row.add_child(_swap_btn)
	_remove_btn = Button.new()
	_remove_btn.text = "Remove Selected"
	_remove_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_remove_btn.pressed.connect(_on_remove_pressed)
	swap_row.add_child(_remove_btn)

	_status_label = Label.new()
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(_status_label)

	_file_dialog = EditorFileDialog.new()
	_file_dialog.access = EditorFileDialog.ACCESS_FILESYSTEM
	add_child(_file_dialog)
	_list.item_selected.connect(_on_list_selection_changed)


func open_dialog() -> void:
	HalfLifeToolsSettings.ensure_defaults()
	if _source_folder_edit.text.strip_edges().is_empty():
		_source_folder_edit.text = _guess_default_player_skins_folder()
	_target_edit.text = ""
	_target_node = null
	var selection := EditorInterface.get_selection().get_selected_nodes()
	if not selection.is_empty() and selection[0] is Node3D:
		_target_node = selection[0]
		_target_edit.text = (selection[0] as Node).get_path()
	_status_label.text = ""
	_refresh()
	popup_centered()


func _refresh() -> void:
	var swapper := _resolve_swapper()
	_attach_btn.visible = swapper == null
	_active_label.visible = swapper != null
	_import_btn.disabled = swapper == null
	_list.visible = swapper != null
	_prev_btn.disabled = swapper == null
	_next_btn.disabled = swapper == null
	_clear_btn.disabled = swapper == null
	_swap_btn.disabled = true
	_remove_btn.disabled = true

	_list.clear()
	if swapper == null:
		_active_label.text = ""
		return

	var model_root := swapper.resolve_player_model_root()
	_active_label.text = "Active Swapper: '%s' -> Model: '%s' (%d bones)" % [
		swapper.name,
		model_root.name if model_root != null else "None",
		swapper.get_mapped_bone_count(),
	]
	for i in range(swapper.skin_prefabs.size()):
		var packed := swapper.skin_prefabs[i]
		var label := "<Missing>" if packed == null else packed.resource_path.get_file().get_basename()
		if packed == null:
			label = "<Missing>"
		var marker := "● " if i == swapper.current_skin_index else "   "
		_list.add_item("%s[%d] %s" % [marker, i, label])
		_list.set_item_metadata(_list.item_count - 1, i)
	if _list.item_count > 0:
		_list.select(0)
		_on_list_selection_changed()


func _resolve_swapper() -> MdlPlayerSkinSwapper:
	var target := _resolve_target()
	if target == null:
		return null
	if target is MdlPlayerSkinSwapper:
		return target
	var swapper := _find_swapper_in_parents(target)
	return swapper


func _resolve_target() -> Node3D:
	if _target_node != null and is_instance_valid(_target_node):
		return _target_node
	var path_text := _target_edit.text.strip_edges()
	if path_text.is_empty():
		return null
	var node := get_node_or_null(NodePath(path_text))
	if node is Node3D:
		_target_node = node
		return node
	return null


func _find_swapper_in_parents(node: Node) -> MdlPlayerSkinSwapper:
	var cur := node
	while cur != null:
		if cur is MdlPlayerSkinSwapper:
			return cur
		cur = cur.get_parent()
	return null


func _on_use_selected_pressed() -> void:
	var selection := EditorInterface.get_selection().get_selected_nodes()
	if selection.is_empty() or not selection[0] is Node3D:
		_status_label.text = "Select a player node in the Scene dock first."
		return
	_target_node = selection[0]
	_target_edit.text = (selection[0] as Node).get_path()
	_refresh()


func _on_attach_pressed() -> void:
	var target := _resolve_target()
	if target == null:
		_status_label.text = "Set a valid Target Player node first."
		return
	target.set_script(load("res://addons/halflife_tools/core/mdl_player_skin_swapper.gd"))
	EditorInterface.edit_node(target)
	_status_label.text = "Attached MdlPlayerSkinSwapper to '%s'." % target.name
	_refresh()


func _on_browse_source_pressed() -> void:
	_file_dialog.file_mode = EditorFileDialog.FILE_MODE_OPEN_DIR
	_file_dialog.clear_filters()
	var start := _source_folder_edit.text.strip_edges()
	if start.is_empty():
		start = _guess_default_player_skins_folder()
	if start.is_empty():
		start = ProjectSettings.globalize_path("res://")
	_file_dialog.current_dir = start
	_file_dialog.popup_centered_ratio(0.6)
	_file_dialog.dir_selected.connect(func(dir: String) -> void:
		_source_folder_edit.text = dir
	, CONNECT_ONE_SHOT)


func _on_browse_output_pressed() -> void:
	_file_dialog.file_mode = EditorFileDialog.FILE_MODE_OPEN_DIR
	_file_dialog.clear_filters()
	_file_dialog.current_dir = ProjectSettings.globalize_path("res://")
	_file_dialog.popup_centered_ratio(0.6)
	_file_dialog.dir_selected.connect(func(dir: String) -> void:
		_output_dir_edit.text = dir
	, CONNECT_ONE_SHOT)


func _on_import_folder_pressed() -> void:
	var swapper := _resolve_swapper()
	if swapper == null:
		_status_label.text = "Attach MdlPlayerSkinSwapper to a target first."
		return
	var folder := _source_folder_edit.text.strip_edges()
	var abs_folder := ProjectSettings.globalize_path(folder) if folder.begins_with("res://") else folder
	if folder.is_empty() or not DirAccess.dir_exists_absolute(abs_folder):
		_status_label.text = "Error: HL skins folder not found."
		return

	var main_mdls: Array[String] = []
	_collect_mdls(abs_folder, main_mdls)
	main_mdls.sort_custom(func(a: String, b: String) -> bool: return a.to_lower() < b.to_lower())
	if main_mdls.is_empty():
		_status_label.text = "No .mdl files found in '%s'." % folder
		return

	var added := _import_mdl_paths_into_swapper(main_mdls, swapper)
	_status_label.text = "Imported and added %d skin prefab(s) to '%s'." % [added, swapper.name]
	_refresh()


## Parses, builds and saves each .mdl as a scene (no animations/hitboxes/weapons)
## and registers the resulting PackedScene on the swapper.
func _import_mdl_paths_into_swapper(paths: Array[String], swapper: MdlPlayerSkinSwapper) -> int:
	var skin_opts := MdlPlayerModelBuilder.default_options()
	skin_opts["import_animations"] = false
	skin_opts["import_hitboxes"] = false
	skin_opts["import_attachments"] = false
	skin_opts["import_player_weapons"] = false
	skin_opts["import_view_model_weapons"] = false
	skin_opts["p_weapon_files"] = []
	skin_opts["v_weapon_files"] = []

	var added := 0
	for p in paths:
		if p.is_empty() or not FileAccess.file_exists(p):
			continue
		if _is_companion_mdl(p):
			continue
		var data := MdlV10Parser.parse_file(p)
		if data.is_empty() or bool(data.get("is_sequence_group_file", false)):
			continue
		var build_res := MdlPlayerModelBuilder.build(data, skin_opts)
		var root: Node3D = build_res.get("root", null)
		if root == null:
			continue
		var saved := HalfLifeToolsSettings.save_scene_and_resources(root, build_res, _output_dir_edit.text.strip_edges())
		root.free()
		if saved.is_empty():
			continue
		var packed := load(saved) as PackedScene
		if packed == null:
			continue
		if not _packed_in_list(swapper.skin_prefabs, saved):
			swapper.skin_prefabs.append(packed)
			added += 1
	return added


func _collect_mdls(dir_path: String, out: Array[String]) -> void:
	var da := DirAccess.open(dir_path)
	if da == null:
		return
	da.list_dir_begin()
	var f := da.get_next()
	while not f.is_empty():
		var full := dir_path.path_join(f)
		if da.current_is_dir():
			if not f.begins_with("."):
				_collect_mdls(full, out)
		elif f.to_lower().ends_with(".mdl") and not _is_companion_mdl(full):
			out.append(full)
		f = da.get_next()
	da.list_dir_end()


## *T.mdl external texture files and *01.mdl sequence group files are skipped
## when their base .mdl exists alongside them.
static func _is_companion_mdl(full_path: String) -> bool:
	var stem := full_path.get_file().get_basename()
	if stem.is_empty():
		return true
	var dir := full_path.get_base_dir()
	if stem.length() > 1 and stem.substr(stem.length() - 1, 1).to_lower() == "t":
		if FileAccess.file_exists(dir.path_join(stem.substr(0, stem.length() - 1) + ".mdl")):
			return true
	if stem.length() >= 3:
		var last2 := stem.substr(stem.length() - 2, 2)
		if last2.is_valid_int() and FileAccess.file_exists(dir.path_join(stem.substr(0, stem.length() - 2) + ".mdl")):
			return true
	return false


static func _packed_in_list(list: Array[PackedScene], path: String) -> bool:
	for p in list:
		if p != null and p.resource_path == path:
			return true
	return false


func _on_previous_pressed() -> void:
	var swapper := _resolve_swapper()
	if swapper == null:
		return
	swapper.previous_skin()
	_status_label.text = "Swapped to skin %d without breaking bones." % swapper.current_skin_index
	_refresh()


func _on_next_pressed() -> void:
	var swapper := _resolve_swapper()
	if swapper == null:
		return
	swapper.next_skin()
	_status_label.text = "Swapped to skin %d without breaking bones." % swapper.current_skin_index
	_refresh()


func _on_clear_pressed() -> void:
	var swapper := _resolve_swapper()
	if swapper == null:
		return
	swapper.skin_prefabs.clear()
	swapper.current_skin_index = -1
	_status_label.text = "Cleared skin list."
	_refresh()


func _on_swap_pressed() -> void:
	var selected := _list.get_selected_items()
	if selected.is_empty():
		return
	_swap_at(int(_list.get_item_metadata(selected[0])))


func _swap_at(index: int) -> void:
	var swapper := _resolve_swapper()
	if swapper == null:
		return
	if swapper.swap_skin(index):
		var packed := swapper.skin_prefabs[index]
		var skin_name := packed.resource_path.get_file().get_basename() if packed != null else str(index)
		_status_label.text = "Swapped to skin '%s' without breaking bones." % skin_name
	else:
		_status_label.text = "Swap failed for skin %d." % index
	_refresh()


func _on_remove_pressed() -> void:
	var swapper := _resolve_swapper()
	var selected := _list.get_selected_items()
	if swapper == null or selected.is_empty():
		return
	var index := int(_list.get_item_metadata(selected[0]))
	if index >= 0 and index < swapper.skin_prefabs.size():
		swapper.skin_prefabs.remove_at(index)
		if swapper.current_skin_index >= swapper.skin_prefabs.size():
			swapper.current_skin_index = swapper.skin_prefabs.size() - 1
	_refresh()


func _on_list_selection_changed() -> void:
	_swap_btn.disabled = _list.get_selected_items().is_empty()
	_remove_btn.disabled = _list.get_selected_items().is_empty()


func _can_drop_data(_at_position: Vector2, data) -> bool:
	if data is Array:
		for item in data:
			if item is String and (String(item).to_lower().ends_with(".mdl") or String(item).to_lower().ends_with(".tscn")):
				return true
	return false


func _drop_data(_at_position: Vector2, data) -> void:
	if not (data is Array):
		return
	var swapper := _resolve_swapper()
	if swapper == null:
		_status_label.text = "Attach MdlPlayerSkinSwapper to a target first, then drop skins."
		return

	var mdl_paths: Array[String] = []
	for item in data:
		if not (item is String):
			continue
		var p := String(item)
		var lower := p.to_lower()
		if lower.ends_with(".tscn") and ResourceLoader.exists(p):
			var packed := load(p) as PackedScene
			if packed != null and not _packed_in_list(swapper.skin_prefabs, p):
				swapper.skin_prefabs.append(packed)
		elif lower.ends_with(".mdl"):
			mdl_paths.append(p)

	if not mdl_paths.is_empty():
		var added := _import_mdl_paths_into_swapper(mdl_paths, swapper)
		_status_label.text = "Imported and added %d skin prefab(s) to '%s'." % [added, swapper.name]
	_refresh()


static func _make_header(text: String) -> Label:
	var lbl := Label.new()
	lbl.text = text
	lbl.add_theme_font_override("font_size", 15)
	return lbl


static func _guess_default_player_skins_folder() -> String:
	var hl := HalfLifeToolsSettings.get_half_life_folder()
	if hl.is_empty() or not DirAccess.dir_exists_absolute(hl):
		return ""
	var mod_folder := HalfLifeToolsSettings.get_mod_folder()
	var mod_player := hl.path_join(mod_folder if not mod_folder.is_empty() else "valve").path_join("models").path_join("player")
	if DirAccess.dir_exists_absolute(mod_player):
		return mod_player
	var valve_player := hl.path_join("valve").path_join("models").path_join("player")
	if DirAccess.dir_exists_absolute(valve_player):
		return valve_player
	return ""
