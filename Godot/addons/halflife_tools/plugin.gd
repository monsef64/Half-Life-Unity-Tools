@tool
extends EditorPlugin

## Main EditorPlugin entry point for Half-Life Tools in Godot 4.

var _mdl_importer: MdlImportPlugin
var _bsp_importer: BspImportPlugin
var _skin_swapper_inspector: EditorInspectorPlugin
var _settings_dialog: HalfLifeSettingsDialog
var _mdl_dialog: MdlImporterDialog
var _bsp_dialog: BspImporterDialog
var _setup_dialog: MdlPlayerSetupDialog
var _swapper_dialog: MdlSkinSwapperDialog
var _submenu: PopupMenu


func _enter_tree() -> void:
	HalfLifeToolsSettings.ensure_defaults()

	_mdl_importer = MdlImportPlugin.new()
	_bsp_importer = BspImportPlugin.new()
	add_import_plugin(_mdl_importer)
	add_import_plugin(_bsp_importer)

	_skin_swapper_inspector = load("res://addons/halflife_tools/editor/mdl_skin_swapper_inspector.gd").new()
	add_inspector_plugin(_skin_swapper_inspector)

	var base := EditorInterface.get_base_control()
	_settings_dialog = HalfLifeSettingsDialog.new()
	_mdl_dialog = MdlImporterDialog.new()
	_bsp_dialog = BspImporterDialog.new()
	_setup_dialog = MdlPlayerSetupDialog.new()
	_swapper_dialog = MdlSkinSwapperDialog.new()
	_mdl_dialog.open_settings_requested.connect(func() -> void: _settings_dialog.open_dialog(HalfLifeSettingsDialog.TAB_MDL))
	_bsp_dialog.open_settings_requested.connect(func() -> void: _settings_dialog.open_dialog(HalfLifeSettingsDialog.TAB_BSP))
	_setup_dialog.open_settings_requested.connect(func() -> void: _settings_dialog.open_dialog(HalfLifeSettingsDialog.TAB_MDL))
	_setup_dialog.open_skin_swapper_requested.connect(func() -> void: _swapper_dialog.open_dialog())
	base.add_child(_settings_dialog)
	base.add_child(_mdl_dialog)
	base.add_child(_bsp_dialog)
	base.add_child(_setup_dialog)
	base.add_child(_swapper_dialog)

	_submenu = PopupMenu.new()
	_submenu.add_item("Settings (Paths & Defaults)...", 0)
	_submenu.add_item("MDL Import Settings...", 1)
	_submenu.add_item("BSP Map Import Settings...", 2)
	_submenu.add_separator()
	_submenu.add_item("MDL Model Importer...", 3)
	_submenu.add_item("BSP Map Importer...", 4)
	_submenu.add_separator()
	_submenu.add_item("Player Setup...", 5)
	_submenu.add_item("Skin Swapper...", 6)
	_submenu.id_pressed.connect(_on_menu_id_pressed)
	add_tool_submenu_item("Half-Life Tools", _submenu)


func _exit_tree() -> void:
	remove_tool_menu_item("Half-Life Tools")
	if _submenu != null:
		_submenu.queue_free()
		_submenu = null

	if _mdl_importer != null:
		remove_import_plugin(_mdl_importer)
		_mdl_importer = null
	if _bsp_importer != null:
		remove_import_plugin(_bsp_importer)
		_bsp_importer = null
	if _skin_swapper_inspector != null:
		remove_inspector_plugin(_skin_swapper_inspector)
		_skin_swapper_inspector = null

	for dlg in [_settings_dialog, _mdl_dialog, _bsp_dialog, _setup_dialog, _swapper_dialog]:
		if dlg != null and is_instance_valid(dlg):
			dlg.queue_free()
	_settings_dialog = null
	_mdl_dialog = null
	_bsp_dialog = null
	_setup_dialog = null
	_swapper_dialog = null


func _on_menu_id_pressed(id: int) -> void:
	match id:
		0:
			_settings_dialog.open_dialog(HalfLifeSettingsDialog.TAB_PATHS)
		1:
			_settings_dialog.open_dialog(HalfLifeSettingsDialog.TAB_MDL)
		2:
			_settings_dialog.open_dialog(HalfLifeSettingsDialog.TAB_BSP)
		3:
			_mdl_dialog.open_dialog()
		4:
			_bsp_dialog.open_dialog()
		5:
			_setup_dialog.open_dialog()
		6:
			_swapper_dialog.open_dialog()
