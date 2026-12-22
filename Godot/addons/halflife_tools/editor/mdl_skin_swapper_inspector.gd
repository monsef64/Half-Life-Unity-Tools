@tool
extends EditorInspectorPlugin

## Custom inspector for MdlPlayerSkinSwapper (port of Unity's
## MdlPlayerSkinSwapperEditor): live bone-mapping info plus quick skin switching.


func _can_handle(object: Object) -> bool:
	return object is MdlPlayerSkinSwapper


func _parse_begin(object: Object) -> void:
	var swapper := object as MdlPlayerSkinSwapper
	if swapper == null:
		return

	var model_root := swapper.resolve_player_model_root()
	var bone_count := swapper.get_mapped_bone_count()

	var info := Label.new()
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if model_root != null and bone_count > 0:
		info.text = "Target PlayerModel: '%s' (%d skeleton bones mapped).\nSwaps character meshes & materials by bone name without breaking bones, animations, or mounted weapons." % [
			model_root.name, bone_count,
		]
	else:
		info.text = "No PlayerModel with a Skeleton3D detected yet. Assign PlayerModel Root in the inspector."
	add_custom_control(info)

	var header := Label.new()
	header.text = "Quick Skin Switch (Preserves Bones)"
	header.add_theme_font_override("font_size", 14)
	add_custom_control(header)

	var nav_row := HBoxContainer.new()
	var prev_btn := Button.new()
	prev_btn.text = "< Previous Skin"
	prev_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	prev_btn.disabled = swapper.skin_prefabs.is_empty()
	prev_btn.pressed.connect(func() -> void:
		swapper.previous_skin()
		_refresh_inspector(swapper)
	)
	nav_row.add_child(prev_btn)
	var next_btn := Button.new()
	next_btn.text = "Next Skin >"
	next_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	next_btn.disabled = swapper.skin_prefabs.is_empty()
	next_btn.pressed.connect(func() -> void:
		swapper.next_skin()
		_refresh_inspector(swapper)
	)
	nav_row.add_child(next_btn)
	add_custom_control(nav_row)

	for i in range(swapper.skin_prefabs.size()):
		var packed := swapper.skin_prefabs[i]
		var skin_name := "<Missing Prefab>" if packed == null else packed.resource_path.get_file().get_basename()
		var is_current := i == swapper.current_skin_index

		var row := HBoxContainer.new()
		var lbl := Label.new()
		lbl.text = ("● [%d] %s" if is_current else "   [%d] %s") % [i, skin_name]
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(lbl)

		var swap_btn := Button.new()
		swap_btn.text = "Swap"
		swap_btn.disabled = packed == null
		var index := i
		swap_btn.pressed.connect(func() -> void:
			swapper.swap_skin(index)
			_refresh_inspector(swapper)
		)
		row.add_child(swap_btn)
		add_custom_control(row)


func _refresh_inspector(swapper: MdlPlayerSkinSwapper) -> void:
	if swapper != null and is_instance_valid(swapper):
		EditorInterface.get_inspector().edit(swapper)
