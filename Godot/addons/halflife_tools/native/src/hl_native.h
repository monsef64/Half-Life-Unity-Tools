#pragma once

#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/classes/skeleton3d.hpp>
#include <godot_cpp/classes/mesh.hpp>
#include <godot_cpp/classes/array_mesh.hpp>
#include <godot_cpp/classes/ref.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/array.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <godot_cpp/variant/packed_byte_array.hpp>

using namespace godot;

// Native (GDExtension) implementations of the hot GoldSrc MDL paths:
//  - parse_mdl: full .mdl v10 parser, output identical to MdlV10Parser.parse_file
//  - build_mdl_mesh: skinned ArrayMesh builder, output identical to
//    MdlPlayerModelBuilder._build_single_model_mesh
// GDScript wrappers call these first and fall back to the original GDScript
// implementation whenever native returns an empty/null result.
class HLToolsNative : public RefCounted {
	GDCLASS(HLToolsNative, RefCounted);

public:
	Dictionary parse_mdl(const String &path);
	Ref<ArrayMesh> build_mdl_mesh(const Dictionary &model, const Dictionary &data,
			Skeleton3D *skeleton, int64_t skin_family, double scale,
			const Array &materials);

protected:
	static void _bind_methods();
};
