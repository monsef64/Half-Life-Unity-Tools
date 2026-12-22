@tool
class_name MdlPlayerSetupDialog
extends AcceptDialog

## Editor dialog under Project > Tools > Half-Life Tools > Player Setup... that sets
## up a Player into the active scene with hierarchy:
##   Root > PlayerModel (localPosition.y = 1.0 by default to align feet to Root)
## without creating or attaching any gameplay scripts, optionally adding a
## first-person Camera for v_weapons at player eye height.

signal open_settings_requested
signal open_skin_swapper_requested

const MODE_EXISTING := 0
const MODE_IMPORT := 1

var _mode_opt: OptionButton
var _existing_vbox: VBoxContainer
var _import_vbox: VBoxContainer
var _scene_path_edit: LineEdit
var _mdl_path_edit: LineEdit
var _output_dir_edit: LineEdit
var _include_anims_cb: CheckBox
var _generate_hitboxes_cb: CheckBox
var _import_p_weapons_cb: CheckBox
var _import_v_weapons_cb: CheckBox

var _root_name_edit: LineEdit
var _model_name_edit: LineEdit
var _y_offset_spin: SpinBox
var _pos_x_spin: SpinBox
var _pos_y_spin: SpinBox
var _pos_z_spin: SpinBox

var _create_camera_cb: CheckBox
var _camera_name_edit: LineEdit
var _eye_offset_spin: SpinBox
var _fov_spin: SpinBox
var _near_spin: SpinBox
var _parent_vm_cb: CheckBox
var _attach_swapper_cb: CheckBox

var _status_label: Label
var _file_dialog: EditorFileDialog


func _init() -> void:
	title = "Half-Life Tools — Player Setup"
	min_size = Vector2i(520, 620)
	ok_button_text = "Setup Player to Scene"
	dialog_hide_on_ok = false
	_build_ui()


func _build_ui() -> void:
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(480, 560)
	add_child(scroll)

	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 6)
	scroll.add_child(vb)

	var header := Label.new()
	header.text = "Half-Life Player Setup"
	header.add_theme_font_override("font_size", 16)
	vb.add_child(header)

	var info := Label.new()
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.text = "Sets up a Player into the active scene with hierarchy:\n  Root > PlayerModel (Y = 1 to match player foot)\nOptionally creates a first-person Camera for v_weapons at player eye height."
	vb.add_child(info)

	vb.add_child(HSeparator.new())
	vb.add_child(_make_header("Player Model Source"))

	_mode_opt = OptionButton.new()
	_mode_opt.add_item("Import from .mdl File", MODE_IMPORT)
	_mode_opt.add_item("Use Existing Scene / PackedScene", MODE_EXISTING)
	_mode_opt.select(0)
	_mode_opt.item_selected.connect(func(index: int) -> void: _update_mode_visibility())
	vb.add_child(_mode_opt)

	_import_vbox = VBoxContainer.new()
	vb.add_child(_import_vbox)

	var mdl_row := HBoxContainer.new()
	_import_vbox.add_child(mdl_row)
	var mdl_lbl := Label.new()
	mdl_lbl.text = "MDL Path:"
	mdl_lbl.custom_minimum_size = Vector2(140, 0)
	mdl_row.add_child(mdl_lbl)
	_mdl_path_edit = LineEdit.new()
	_mdl_path_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_mdl_path_edit.placeholder_text = "Path to player .mdl (e.g. gordon.mdl)"
	mdl_row.add_child(_mdl_path_edit)
	var browse_mdl_btn := Button.new()
	browse_mdl_btn.text = "Browse..."
	browse_mdl_btn.pressed.connect(_on_browse_mdl_pressed)
	mdl_row.add_child(browse_mdl_btn)

	var out_row := HBoxContainer.new()
	_import_vbox.add_child(out_row)
	var out_lbl := Label.new()
	out_lbl.text = "Output Folder:"
	out_lbl.custom_minimum_size = Vector2(140, 0)
	out_row.add_child(out_lbl)
	_output_dir_edit = LineEdit.new()
	_output_dir_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_output_dir_edit.text = HalfLifeToolsSettings.get_default_model_output_folder()
	out_row.add_child(_output_dir_edit)

	_include_anims_cb = CheckBox.new()
	_include_anims_cb.text = "Include Animations"
	_include_anims_cb.button_pressed = true
	_import_vbox.add_child(_include_anims_cb)

	_generate_hitboxes_cb = CheckBox.new()
	_generate_hitboxes_cb.text = "Generate Hitboxes"
	_import_vbox.add_child(_generate_hitboxes_cb)

	_import_p_weapons_cb = CheckBox.new()
	_import_p_weapons_cb.text = "Import Player p_weapons"
	_import_vbox.add_child(_import_p_weapons_cb)

	_import_v_weapons_cb = CheckBox.new()
	_import_v_weapons_cb.text = "Import Viewmodel v_weapons"
	_import_vbox.add_child(_import_v_weapons_cb)

	var mdl_settings_row := HBoxContainer.new()
	_import_vbox.add_child(mdl_settings_row)
	var uses_defaults_lbl := Label.new()
	uses_defaults_lbl.text = "Uses defaults from MDL Import Settings"
	uses_defaults_lbl.add_theme_font_override("font_size", 12)
	uses_defaults_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mdl_settings_row.add_child(uses_defaults_lbl)
	var mdl_settings_btn := Button.new()
	mdl_settings_btn.text = "MDL Settings..."
	mdl_settings_btn.pressed.connect(func() -> void: open_settings_requested.emit())
	mdl_settings_row.add_child(mdl_settings_btn)

	_existing_vbox = VBoxContainer.new()
	vb.add_child(_existing_vbox)

	var scene_row := HBoxContainer.new()
	_existing_vbox.add_child(scene_row)
	var scene_lbl := Label.new()
	scene_lbl.text = "Player Scene:"
	scene_lbl.custom_minimum_size = Vector2(140, 0)
	scene_row.add_child(scene_lbl)
	_scene_path_edit = LineEdit.new()
	_scene_path_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scene_path_edit.placeholder_text = "Path to imported player .tscn"
	scene_row.add_child(_scene_path_edit)
	var browse_scene_btn := Button.new()
	browse_scene_btn.text = "Browse..."
	browse_scene_btn.pressed.connect(_on_browse_scene_pressed)
	scene_row.add_child(browse_scene_btn)

	vb.add_child(HSeparator.new())
	vb.add_child(_make_header("Scene Hierarchy & Alignment"))

	var root_row := HBoxContainer.new()
	vb.add_child(root_row)
	var root_lbl := Label.new()
	root_lbl.text = "Root Name:"
	root_lbl.custom_minimum_size = Vector2(140, 0)
	root_row.add_child(root_lbl)
	_root_name_edit = LineEdit.new()
	_root_name_edit.text = "Root"
	_root_name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_row.add_child(_root_name_edit)

	var model_row := HBoxContainer.new()
	vb.add_child(model_row)
	var model_lbl := Label.new()
	model_lbl.text = "PlayerModel Name:"
	model_lbl.custom_minimum_size = Vector2(140, 0)
	model_row.add_child(model_lbl)
	_model_name_edit = LineEdit.new()
	_model_name_edit.text = "PlayerModel"
	_model_name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	model_row.add_child(_model_name_edit)

	var y_row := HBoxContainer.new()
	vb.add_child(y_row)
	var y_lbl := Label.new()
	y_lbl.text = "PlayerModel Y Offset:"
	y_lbl.custom_minimum_size = Vector2(140, 0)
	y_row.add_child(y_lbl)
	_y_offset_spin = SpinBox.new()
	_y_offset_spin.min_value = -100.0
	_y_offset_spin.max_value = 100.0
	_y_offset_spin.step = 0.001
	_y_offset_spin.value = 1.0
	_y_offset_spin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	y_row.add_child(_y_offset_spin)
	var y1_btn := Button.new()
	y1_btn.text = "Y = 1"
	y1_btn.pressed.connect(func() -> void: _y_offset_spin.value = 1.0)
	y_row.add_child(y1_btn)

	var pos_row := HBoxContainer.new()
	vb.add_child(pos_row)
	var pos_lbl := Label.new()
	pos_lbl.text = "Spawn Position:"
	pos_lbl.custom_minimum_size = Vector2(140, 0)
	pos_row.add_child(pos_lbl)
	_pos_x_spin = _make_pos_spin()
	_pos_y_spin = _make_pos_spin()
	_pos_z_spin = _make_pos_spin()
	pos_row.add_child(_pos_x_spin)
	pos_row.add_child(_pos_y_spin)
	pos_row.add_child(_pos_z_spin)
	var pivot_btn := Button.new()
	pivot_btn.text = "Scene Pivot"
	pivot_btn.pressed.connect(_on_scene_pivot_pressed)
	pos_row.add_child(pivot_btn)

	vb.add_child(HSeparator.new())
	vb.add_child(_make_header("Viewmodel Camera (v_weapons)"))

	_create_camera_cb = CheckBox.new()
	_create_camera_cb.text = "Create Camera for v_weapons"
	_create_camera_cb.button_pressed = true
	_create_camera_cb.toggled.connect(func(_on: bool) -> void: _update_camera_visibility())
	vb.add_child(_create_camera_cb)

	var cam_box := VBoxContainer.new()
	cam_box.name = "CameraOptions"
	vb.add_child(cam_box)

	var cam_name_row := HBoxContainer.new()
	cam_box.add_child(cam_name_row)
	var cam_name_lbl := Label.new()
	cam_name_lbl.text = "Camera Name:"
	cam_name_lbl.custom_minimum_size = Vector2(140, 0)
	cam_name_row.add_child(cam_name_lbl)
	_camera_name_edit = LineEdit.new()
	_camera_name_edit.text = "ViewModelCamera"
	_camera_name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cam_name_row.add_child(_camera_name_edit)

	var eye_row := HBoxContainer.new()
	cam_box.add_child(eye_row)
	var eye_lbl := Label.new()
	eye_lbl.text = "Eye Y Offset (vs PlayerModel):"
	eye_lbl.custom_minimum_size = Vector2(140, 0)
	eye_row.add_child(eye_lbl)
	_eye_offset_spin = SpinBox.new()
	_eye_offset_spin.min_value = -10.0
	_eye_offset_spin.max_value = 10.0
	_eye_offset_spin.step = 0.0001
	_eye_offset_spin.value = GoldSrcCoordinates.get_player_eye_local_position().y
	_eye_offset_spin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	eye_row.add_child(_eye_offset_spin)
	var eye_btn := Button.new()
	eye_btn.text = "Eye (0.7112)"
	eye_btn.pressed.connect(func() -> void: _eye_offset_spin.value = GoldSrcCoordinates.get_player_eye_local_position().y)
	eye_row.add_child(eye_btn)

	var fov_row := HBoxContainer.new()
	cam_box.add_child(fov_row)
	var fov_lbl := Label.new()
	fov_lbl.text = "Field of View:"
	fov_lbl.custom_minimum_size = Vector2(140, 0)
	fov_row.add_child(fov_lbl)
	_fov_spin = SpinBox.new()
	_fov_spin.min_value = 40.0
	_fov_spin.max_value = 120.0
	_fov_spin.step = 0.1
	_fov_spin.value = 74.0
	_fov_spin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fov_row.add_child(_fov_spin)

	var near_row := HBoxContainer.new()
	cam_box.add_child(near_row)
	var near_lbl := Label.new()
	near_lbl.text = "Near Clip Plane:"
	near_lbl.custom_minimum_size = Vector2(140, 0)
	near_row.add_child(near_lbl)
	_near_spin = SpinBox.new()
	_near_spin.min_value = 0.001
	_near_spin.max_value = 10.0
	_near_spin.step = 0.001
	_near_spin.value = 0.01
	_near_spin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	near_row.add_child(_near_spin)

	_parent_vm_cb = CheckBox.new()
	_parent_vm_cb.text = "Parent ViewModels under Camera (if present)"
	_parent_vm_cb.button_pressed = true
	cam_box.add_child(_parent_vm_cb)

	vb.add_child(HSeparator.new())
	vb.add_child(_make_header("Skin Swapper (Optional)"))

	var swapper_row := HBoxContainer.new()
	vb.add_child(swapper_row)
	_attach_swapper_cb = CheckBox.new()
	_attach_swapper_cb.text = "Attach MdlPlayerSkinSwapper on Root"
	_attach_swapper_cb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	swapper_row.add_child(_attach_swapper_cb)
	var swapper_btn := Button.new()
	swapper_btn.text = "Skin Swapper..."
	swapper_btn.pressed.connect(func() -> void: open_skin_swapper_requested.emit())
	swapper_row.add_child(swapper_btn)

	_status_label = Label.new()
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(_status_label)

	_file_dialog = EditorFileDialog.new()
	_file_dialog.access = EditorFileDialog.ACCESS_FILESYSTEM
	add_child(_file_dialog)

	_update_mode_visibility()
	_update_camera_visibility()


func open_dialog() -> void:
	HalfLifeToolsSettings.ensure_defaults()
	var defs := HalfLifeToolsSettings.get_mdl_import_settings()
	_output_dir_edit.text = HalfLifeToolsSettings.get_default_model_output_folder()
	_include_anims_cb.button_pressed = bool(defs.get("import_animations", true))
	_generate_hitboxes_cb.button_pressed = bool(defs.get("import_hitboxes", true))
	_import_p_weapons_cb.button_pressed = bool(defs.get("import_player_weapons", false))
	_import_v_weapons_cb.button_pressed = bool(defs.get("import_view_model_weapons", false))
	_eye_offset_spin.value = GoldSrcCoordinates.get_player_eye_local_position(float(defs.get("scale", GoldSrcCoordinates.DEFAULT_SCALE))).y
	_status_label.text = ""
	popup_centered()


func _update_mode_visibility() -> void:
	var mode := _mode_opt.get_selected_id()
	_import_vbox.visible = mode == MODE_IMPORT
	_existing_vbox.visible = mode == MODE_EXISTING


func _select_mode(mode_id: int) -> void:
	for i in range(_mode_opt.item_count):
		if _mode_opt.get_item_id(i) == mode_id:
			_mode_opt.select(i)
			break
	_update_mode_visibility()


func _update_camera_visibility() -> void:
	var cam_box := _find_child_by_name(self, "CameraOptions")
	if cam_box != null:
		cam_box.visible = _create_camera_cb.button_pressed


func _on_browse_mdl_pressed() -> void:
	_file_dialog.file_mode = EditorFileDialog.FILE_MODE_OPEN_FILE
	_file_dialog.clear_filters()
	_file_dialog.add_filter("*.mdl", "GoldSrc MDL Model")
	var hl := HalfLifeToolsSettings.get_half_life_folder()
	var start := _mdl_path_edit.text.strip_edges()
	if start.is_empty() or not FileAccess.file_exists(start):
		start = ""
		var mod_mdl := ""
		if not hl.is_empty():
			mod_mdl = hl.path_join(HalfLifeToolsSettings.get_mod_folder()).path_join("models")
		start = mod_mdl if not mod_mdl.is_empty() and DirAccess.dir_exists_absolute(mod_mdl) else (hl if not hl.is_empty() else ProjectSettings.globalize_path("res://"))
	if not start.is_empty():
		_file_dialog.current_dir = start
	_file_dialog.popup_centered_ratio(0.65)
	_file_dialog.file_selected.connect(func(path: String) -> void:
		_mdl_path_edit.text = path
	, CONNECT_ONE_SHOT)


func _on_browse_scene_pressed() -> void:
	_file_dialog.file_mode = EditorFileDialog.FILE_MODE_OPEN_FILE
	_file_dialog.clear_filters()
	_file_dialog.add_filter("*.tscn", "Godot Scene")
	_file_dialog.current_dir = ProjectSettings.globalize_path(HalfLifeToolsSettings.get_default_model_output_folder())
	_file_dialog.popup_centered_ratio(0.65)
	_file_dialog.file_selected.connect(func(path: String) -> void:
		_scene_path_edit.text = path
	, CONNECT_ONE_SHOT)


func _on_scene_pivot_pressed() -> void:
	var edited := EditorInterface.get_edited_scene_root()
	if edited != null:
		var origin := edited.global_position
		_pos_x_spin.value = origin.x
		_pos_y_spin.value = origin.y
		_pos_z_spin.value = origin.z


func _setup_player_in_scene() -> void:
	var mode := _mode_opt.get_selected_id()
	var packed: PackedScene = null

	if mode == MODE_IMPORT:
		var mdl_path := _mdl_path_edit.text.strip_edges()
		if mdl_path.is_empty() or not FileAccess.file_exists(mdl_path):
			_status_label.text = "Select a Player .mdl file first."
			return

		var opts := HalfLifeToolsSettings.get_mdl_import_settings()
		opts["import_animations"] = _include_anims_cb.button_pressed
		opts["import_hitboxes"] = _generate_hitboxes_cb.button_pressed
		opts["import_player_weapons"] = _import_p_weapons_cb.button_pressed
		opts["import_view_model_weapons"] = _import_v_weapons_cb.button_pressed
		if bool(opts.get("import_player_weapons", false)):
			opts["p_weapon_files"] = HalfLifeToolsSettings.resolve_selected_p_weapon_entries(
				opts.get("selected_p_weapons", HalfLifeToolsSettings.default_p_weapon_ids()), mdl_path)
		if bool(opts.get("import_view_model_weapons", false)):
			opts["v_weapon_files"] = HalfLifeToolsSettings.resolve_selected_v_weapon_entries(
				opts.get("selected_v_weapons", HalfLifeToolsSettings.default_v_weapon_ids()), mdl_path)

		var data := MdlV10Parser.parse_file(mdl_path)
		if data.is_empty():
			_status_label.text = "Failed to parse MDL v10 file (see Output log)."
			return

		var build_res := MdlPlayerModelBuilder.build(data, opts)
		var build_root: Node3D = build_res.get("root", null)
		if build_root == null:
			_status_label.text = "Failed to import .mdl model."
			return

		var saved := HalfLifeToolsSettings.save_scene_and_resources(build_root, build_res, _output_dir_edit.text.strip_edges())
		build_root.free()
		if saved.is_empty():
			_status_label.text = "Failed to save imported model scene."
			return
		packed = load(saved) as PackedScene
		if packed == null:
			_status_label.text = "Failed to load saved model scene '%s'." % saved
			return
	else:
		var scene_path := _scene_path_edit.text.strip_edges()
		if scene_path.is_empty() or not ResourceLoader.exists(scene_path):
			_status_label.text = "Select a Player Scene (.tscn) first."
			return
		packed = load(scene_path) as PackedScene
		if packed == null:
			_status_label.text = "Failed to load scene '%s'." % scene_path
			return

	var root_name := _root_name_edit.text.strip_edges()
	if root_name.is_empty():
		root_name = "Root"
	var model_name := _model_name_edit.text.strip_edges()
	if model_name.is_empty():
		model_name = "PlayerModel"
	var spawn_pos := Vector3(_pos_x_spin.value, _pos_y_spin.value, _pos_z_spin.value)
	var y_offset := _y_offset_spin.value

	var root := Node3D.new()
	root.name = root_name
	root.position = spawn_pos

	var model := packed.instantiate()
	model.name = model_name
	root.add_child(model)
	model.position = Vector3(0.0, y_offset, 0.0)
	model.rotation = Vector3.ZERO
	model.scale = Vector3.ONE

	var camera_summary := ""
	if _create_camera_cb.button_pressed:
		var cam_name := _camera_name_edit.text.strip_edges()
		if cam_name.is_empty():
			cam_name = "ViewModelCamera"
		var cam := Camera3D.new()
		cam.name = cam_name
		root.add_child(cam)
		cam.position = Vector3(0.0, y_offset + _eye_offset_spin.value, 0.0)
		cam.rotation = Vector3.ZERO
		cam.fov = clampf(_fov_spin.value, 1.0, 179.0)
		cam.near = maxf(_near_spin.value, 0.001)

		if _parent_vm_cb.button_pressed:
			var view_models := _find_child_by_name(model, "ViewModels")
			if view_models != null:
				view_models.reparent(cam, true)

		camera_summary = " + '%s' (Y=%.4f, near=%.3f)" % [cam_name, cam.position.y, cam.near]

	if _attach_swapper_cb.button_pressed:
		root.set_script(load("res://addons/halflife_tools/core/mdl_player_skin_swapper.gd"))
		root.set("player_model_root", model)

	if not HalfLifeToolsSettings.spawn_node_in_active_scene(root):
		root.queue_free()
		_status_label.text = "No active edited scene is open. Open or create a 3D scene first."
		return

	_status_label.text = "Created '%s > %s' in scene at %s (PlayerModel local Y = %.3f)%s." % [
		root_name, model_name, spawn_pos, y_offset, camera_summary,
	]


func _can_drop_data(_at_position: Vector2, data) -> bool:
	if data is Array:
		for item in data:
			if item is String:
				var lower := String(item).to_lower()
				if lower.ends_with(".mdl") or lower.ends_with(".tscn"):
					return true
	return false


func _drop_data(_at_position: Vector2, data) -> void:
	if not (data is Array):
		return
	for item in data:
		if not (item is String):
			continue
		var p := String(item)
		var lower := p.to_lower()
		if lower.ends_with(".mdl"):
			_select_mode(MODE_IMPORT)
			_mdl_path_edit.text = p
			return
		if lower.ends_with(".tscn"):
			_select_mode(MODE_EXISTING)
			_scene_path_edit.text = p
			return


static func _find_child_by_name(root_node: Node, child_name: String) -> Node:
	for c in root_node.get_children():
		if String(c.name) == child_name:
			return c
		var found := _find_child_by_name(c, child_name)
		if found != null:
			return found
	return null


func _make_pos_spin() -> SpinBox:
	var spin := SpinBox.new()
	spin.min_value = -10000.0
	spin.max_value = 10000.0
	spin.step = 0.01
	spin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return spin


static func _make_header(text: String) -> Label:
	var lbl := Label.new()
	lbl.text = text
	lbl.add_theme_font_override("font_size", 15)
	return lbl
