#pragma once

#include <godot_cpp/classes/mesh.hpp>
#include <godot_cpp/classes/array_mesh.hpp>
#include <godot_cpp/classes/skeleton3d.hpp>
#include <godot_cpp/variant/array.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <godot_cpp/classes/ref.hpp>

// Native port of MdlPlayerModelBuilder._build_single_model_mesh.
// Returns an empty Ref (null) on failure or when there are no surfaces — the
// GDScript wrapper falls back to the original implementation in that case.
godot::Ref<godot::ArrayMesh> hl_build_mdl_mesh(const godot::Dictionary &model,
		const godot::Dictionary &data, godot::Skeleton3D *skeleton,
		int64_t skin_family, double scale, const godot::Array &materials);
