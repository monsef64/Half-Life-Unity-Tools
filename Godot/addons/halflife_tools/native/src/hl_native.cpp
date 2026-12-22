#include "hl_native.h"

#include "mdl_mesh_builder.h"
#include "mdl_parser.h"

#include <godot_cpp/variant/utility_functions.hpp>

Dictionary HLToolsNative::parse_mdl(const String &path) {
	return hl_parse_mdl(path);
}

Ref<ArrayMesh> HLToolsNative::build_mdl_mesh(const Dictionary &model, const Dictionary &data,
		Skeleton3D *skeleton, int64_t skin_family, double scale,
		const Array &materials) {
	return hl_build_mdl_mesh(model, data, skeleton, skin_family, scale, materials);
}

void HLToolsNative::_bind_methods() {
	ClassDB::bind_method(D_METHOD("parse_mdl", "path"), &HLToolsNative::parse_mdl);
	ClassDB::bind_method(D_METHOD("build_mdl_mesh", "model", "data", "skeleton", "skin_family", "scale", "materials"),
			&HLToolsNative::build_mdl_mesh);
}
