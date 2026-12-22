@tool
class_name MdlPlayerSkinSwapper
extends Node3D

## Attach to a Player Root (or PlayerModel) to swap Half-Life character skins/models
## at runtime or in Edit Mode without breaking the Skeleton3D bones, AnimationPlayer,
## HitBoxes, or mounted p_weapons / ViewModels.
##
## Port of Unity's MdlPlayerSkinSwapper: character meshes are copied by relative path
## while skinning indices are remapped by BONE NAME onto the live target skeleton, so
## bones, animations, and mounted weapons never break.

@export var player_model_root: Node3D = null
@export var skin_prefabs: Array[PackedScene] = []
@export var current_skin_index: int = -1
@export var apply_on_start: bool = false
@export var create_missing_extra_bones: bool = true


func _ready() -> void:
	if apply_on_start and current_skin_index >= 0 and current_skin_index < skin_prefabs.size():
		swap_skin(current_skin_index)


## Swaps to the skin prefab at `index` without breaking bones.
func swap_skin(index: int) -> bool:
	if index < 0 or index >= skin_prefabs.size():
		return false
	var packed := skin_prefabs[index]
	if packed == null:
		return false
	if not apply_skin(packed):
		return false
	current_skin_index = index
	return true


## Swaps to the first skin prefab whose name matches `skin_name` (case-insensitive).
func swap_skin_by_name(skin_name: String) -> bool:
	var target := skin_name.strip_edges()
	if target.is_empty():
		return false
	for i in range(skin_prefabs.size()):
		var packed := skin_prefabs[i]
		if packed == null:
			continue
		var packed_name := packed.resource_path.get_file().get_basename()
		if packed_name.is_empty():
			var state := packed.get_state()
			if state.get_node_count() > 0:
				packed_name = String(state.get_node_name(0))
		if packed_name.to_lower() == target.to_lower():
			return swap_skin(i)
	return false


## Cycles to the next skin prefab in the list.
func next_skin() -> bool:
	if skin_prefabs.is_empty():
		return false
	var next := (current_skin_index + 1) % skin_prefabs.size()
	if next < 0:
		next = 0
	return swap_skin(next)


## Cycles to the previous skin prefab in the list.
func previous_skin() -> bool:
	if skin_prefabs.is_empty():
		return false
	var prev := skin_prefabs.size() - 1 if current_skin_index <= 0 else current_skin_index - 1
	return swap_skin(prev)


## Applies all character bodypart meshes from `skin_scene` onto the active PlayerModel
## while rebinding every MeshInstance3D's skinning indices to the live target skeleton.
func apply_skin(skin_scene: PackedScene) -> bool:
	if skin_scene == null:
		return false

	var target_root := resolve_player_model_root()
	if target_root == null:
		push_warning("[MdlPlayerSkinSwapper] Could not locate PlayerModel root with a Skeleton3D.")
		return false
	var target_skel := _find_skeleton(target_root)
	if target_skel == null:
		push_warning("[MdlPlayerSkinSwapper] Target '%s' has no Skeleton3D to bind to." % target_root.name)
		return false

	var source_root := skin_scene.instantiate()
	if source_root == null:
		return false

	var source_model := _unwrap_skin_source_root(source_root)
	var source_skel := _find_skeleton(source_model)
	if source_skel == null:
		push_warning("[MdlPlayerSkinSwapper] Skin '%s' has no Skeleton3D." % skin_scene.resource_path)
		source_root.free()
		return false

	if create_missing_extra_bones:
		_ensure_missing_bones(source_skel, target_skel)

	var target_lookup := {}
	for b in range(target_skel.get_bone_count()):
		var key := String(target_skel.get_bone_name(b)).to_lower()
		if not target_lookup.has(key):
			target_lookup[key] = b

	# Collect existing character bodypart meshes on target (never touching Weapons/ViewModels)
	var existing: Dictionary = {}
	_collect_character_meshes(target_root, target_root, existing)

	# Collect source bodypart meshes from the skin scene
	var source_meshes: Dictionary = {}
	_collect_character_meshes(source_model, source_model, source_meshes)
	if source_meshes.is_empty():
		push_warning("[MdlPlayerSkinSwapper] Skin '%s' has no character meshes." % skin_scene.resource_path)
		source_root.free()
		return false

	var unused: Dictionary = existing.duplicate()
	for rel_path in source_meshes:
		var src: MeshInstance3D = source_meshes[rel_path]
		if src == null:
			continue
		var dst := _get_or_create_bodypart_node(target_root, String(rel_path))
		if dst == null:
			continue
		unused.erase(rel_path)

		dst.visible = src.visible
		dst.mesh = _remap_mesh_for_target(src, source_skel, target_skel, target_lookup)
		dst.skeleton = dst.get_path_to(target_skel)
		dst.skin = null

	# Hide leftover renderers from any previous skin with more bodyparts.
	for rel_path in unused:
		var leftover: Node = unused[rel_path]
		if leftover != null and is_instance_valid(leftover) and leftover is Node3D:
			(leftover as Node3D).visible = false

	source_root.free()
	return true


## Returns the number of bones currently detected on the target PlayerModel skeleton.
func get_mapped_bone_count() -> int:
	var target_root := resolve_player_model_root()
	if target_root == null:
		return 0
	var target_skel := _find_skeleton(target_root)
	return 0 if target_skel == null else target_skel.get_bone_count()


func resolve_player_model_root() -> Node3D:
	if player_model_root != null and is_instance_valid(player_model_root):
		return player_model_root

	for c in get_children():
		if String(c.name).to_lower() == "playermodel":
			return c as Node3D

	if _find_direct_skeleton(self) != null or _has_direct_character_mesh(self):
		return self

	for c in get_children():
		if c is Node3D and _find_skeleton(c) != null:
			return c as Node3D

	return self


static func _unwrap_skin_source_root(source_root: Node) -> Node:
	for c in source_root.get_children():
		if String(c.name).to_lower() == "playermodel" and _find_skeleton(c) != null:
			return c
	return source_root


static func _find_direct_skeleton(node: Node) -> Skeleton3D:
	for c in node.get_children():
		if c is Skeleton3D:
			return c
	return null


static func _find_skeleton(node: Node) -> Skeleton3D:
	if node == null:
		return null
	if node is Skeleton3D:
		return node
	for c in node.get_children():
		var n := String(c.name).to_lower()
		if n == "weapons" or n == "viewmodels":
			continue
		var found := _find_skeleton(c)
		if found != null:
			return found
	return null


static func _has_direct_character_mesh(node: Node) -> bool:
	for c in node.get_children():
		var n := String(c.name).to_lower()
		if n == "weapons" or n == "viewmodels" or n == "skeleton3d":
			continue
		if c is MeshInstance3D:
			return true
	return false


## Creates target bones that the incoming skin has but the target skeleton lacks,
## mirroring their hierarchy and rest transforms (appended, so existing indices stay valid).
static func _ensure_missing_bones(source_skel: Skeleton3D, target_skel: Skeleton3D) -> void:
	for b in range(source_skel.get_bone_count()):
		var bname := source_skel.get_bone_name(b)
		if target_skel.find_bone(bname) >= 0:
			continue
		var new_idx := target_skel.get_bone_count()
		target_skel.add_bone(bname)
		var src_parent := source_skel.get_bone_parent(b)
		if src_parent >= 0:
			var tp := target_skel.find_bone(source_skel.get_bone_name(src_parent))
			if tp >= 0:
				target_skel.set_bone_parent(new_idx, tp)
		target_skel.set_bone_rest(new_idx, source_skel.get_bone_rest(b))
	target_skel.reset_bone_poses()


## Returns the source mesh unchanged when bone orders already match, otherwise a
## duplicate with ARRAY_BONE indices remapped by bone name onto the target skeleton.
static func _remap_mesh_for_target(
		src: MeshInstance3D,
		source_skel: Skeleton3D,
		target_skel: Skeleton3D,
		target_lookup: Dictionary) -> ArrayMesh:
	var src_mesh := src.mesh
	if src_mesh == null:
		return null

	var src_count := source_skel.get_bone_count()
	var tgt_count := target_skel.get_bone_count()
	var same_order := src_count == tgt_count
	if same_order:
		for b in range(src_count):
			if source_skel.get_bone_name(b) != target_skel.get_bone_name(b):
				same_order = false
				break
	if same_order:
		return src_mesh

	var out := ArrayMesh.new()
	out.resource_name = src_mesh.resource_name
	for s in range(src_mesh.get_surface_count()):
		var arrays := src_mesh.surface_get_arrays(s)
		if arrays.size() > Mesh.ARRAY_BONES and arrays[Mesh.ARRAY_BONES] is PackedInt32Array:
			var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
			for i in range(bones.size()):
				var si := bones[i]
				var ti := -1
				if si >= 0 and si < src_count:
					ti = int(target_lookup.get(String(source_skel.get_bone_name(si)).to_lower(), -1))
				bones[i] = ti if ti >= 0 else 0
			arrays[Mesh.ARRAY_BONES] = bones
		out.add_surface_from_arrays(src_mesh.surface_get_primitive_type(s), arrays)
		out.surface_set_material(s, src_mesh.surface_get_material(s))
	return out


## Collects character MeshInstance3D nodes by path relative to `root_node`,
## skipping the reserved Weapons / ViewModels containers (and never treating the
## Skeleton3D itself as a bodypart).
static func _collect_character_meshes(root_node: Node, current: Node, out: Dictionary) -> void:
	for c in current.get_children():
		var n := String(c.name).to_lower()
		if n == "weapons" or n == "viewmodels":
			continue
		if c is MeshInstance3D:
			out[_relative_path(root_node, c)] = c
		_collect_character_meshes(root_node, c, out)


static func _relative_path(root_node: Node, target: Node) -> String:
	var parts: PackedStringArray = []
	var cur := target
	while cur != null and cur != root_node:
		parts.insert(0, String(cur.name))
		cur = cur.get_parent()
	return "/".join(parts)


## Finds (or creates, mirroring the source structure) the bodypart node for `rel_path`
## under `target_root`.
static func _get_or_create_bodypart_node(target_root: Node, rel_path: String) -> Node3D:
	var parts := rel_path.split("/")
	var parent: Node = target_root
	for i in range(parts.size()):
		var part := parts[i]
		var found: Node = null
		for c in parent.get_children():
			if String(c.name) == part:
				found = c
				break
		if found == null:
			if i == parts.size() - 1:
				var mesh_node := MeshInstance3D.new()
				mesh_node.name = part
				parent.add_child(mesh_node)
				found = mesh_node
			else:
				var container := Node3D.new()
				container.name = part
				parent.add_child(container)
				found = container
		parent = found
	return parent as Node3D
