#include "mdl_mesh_builder.h"

#include <godot_cpp/classes/skeleton3d.hpp>
#include <godot_cpp/classes/standard_material3d.hpp>
#include <godot_cpp/variant/packed_float32_array.hpp>
#include <godot_cpp/variant/packed_int32_array.hpp>
#include <godot_cpp/variant/packed_vector2_array.hpp>
#include <godot_cpp/variant/packed_vector3_array.hpp>
#include <godot_cpp/variant/transform3d.hpp>

#include <cmath>
#include <algorithm>
#include <vector>

using namespace godot;

namespace {

constexpr int64_t TEX_FLATSHADE = 1;

// GoldSrcCoordinates.pos_to_godot
Vector3 pos_to_godot(double gx, double gy, double gz, double scale) {
	return Vector3(static_cast<float>(-gy * scale), static_cast<float>(gz * scale), static_cast<float>(-gx * scale));
}

// GoldSrcCoordinates.dir_to_godot
Vector3 dir_to_godot(double gx, double gy, double gz) {
	return Vector3(static_cast<float>(-gy), static_cast<float>(gz), static_cast<float>(-gx));
}

// MdlPlayerModelBuilder._resolve_skin_ref
int64_t resolve_skin_ref(const Dictionary &data, int64_t skin_ref, int64_t skin_family) {
	const PackedInt32Array table = data.get("skin_ref_table", PackedInt32Array());
	const int64_t num_skin_ref = data.get("num_skin_ref", 0);
	const int64_t num_skin_families = data.get("num_skin_families", 0);
	if (table.is_empty() || num_skin_ref <= 0 || num_skin_families <= 0) {
		return skin_ref;
	}
	const int64_t idx = skin_family * num_skin_ref + skin_ref;
	if (idx >= 0 && idx < table.size()) {
		return table[idx];
	}
	return skin_ref;
}

} // namespace

Ref<ArrayMesh> hl_build_mdl_mesh(const Dictionary &model, const Dictionary &data,
		Skeleton3D *skeleton, int64_t skin_family, double scale,
		const Array &materials) {
	const Array raw_verts = model.get("vertices", Array());
	const Array raw_norms = model.get("normals", Array());
	const PackedByteArray vert_bone_indices = model.get("vert_bone_indices", PackedByteArray());
	const PackedByteArray norm_bone_indices = model.get("norm_bone_indices", PackedByteArray());
	const Array sub_meshes = model.get("meshes", Array());
	if (raw_verts.is_empty() || sub_meshes.is_empty()) {
		return Ref<ArrayMesh>();
	}

	const int64_t bone_count = skeleton != nullptr ? skeleton->get_bone_count() : 0;
	std::vector<Transform3D> global_rests(static_cast<size_t>(bone_count));
	for (int64_t b = 0; b < bone_count; b++) {
		global_rests[b] = skeleton->get_bone_global_rest(b);
	}

	const int64_t vert_count = raw_verts.size();
	PackedVector3Array bind_verts;
	bind_verts.resize(vert_count);
	for (int64_t k = 0; k < vert_count; k++) {
		const Vector3 v = raw_verts[k];
		const Vector3 local_v = pos_to_godot(v.x, v.y, v.z, scale);
		const int64_t b_idx = k < vert_bone_indices.size() ? static_cast<int64_t>(vert_bone_indices[k]) : 0;
		if (b_idx >= 0 && b_idx < bone_count) {
			bind_verts[k] = global_rests[b_idx].xform(local_v);
		} else {
			bind_verts[k] = local_v;
		}
	}

	const int64_t norm_count = raw_norms.size();
	PackedVector3Array bind_norms;
	bind_norms.resize(norm_count);
	for (int64_t k = 0; k < norm_count; k++) {
		const Vector3 n = raw_norms[k];
		const Vector3 local_n = dir_to_godot(n.x, n.y, n.z);
		const int64_t b_idx = k < norm_bone_indices.size() ? static_cast<int64_t>(norm_bone_indices[k]) : 0;
		if (b_idx >= 0 && b_idx < bone_count) {
			bind_norms[k] = global_rests[b_idx].basis.xform(local_n).normalized();
		} else {
			bind_norms[k] = local_n.normalized();
		}
	}

	Ref<ArrayMesh> array_mesh;
	array_mesh.instantiate();

	const Array parsed_textures = data.get("textures", Array());

	for (int64_t m = 0; m < sub_meshes.size(); m++) {
		const Dictionary parsed_mesh = sub_meshes[m];
		const Array tris = parsed_mesh.get("triangles", Array());
		if (tris.is_empty()) {
			continue;
		}

		double tex_w = 1.0;
		double tex_h = 1.0;
		bool is_flat_shade = false;
		const Dictionary mesh_info = parsed_mesh.get("info", Dictionary());
		const int64_t skin_ref = mesh_info.get("skin_ref", 0);
		const int64_t tex_idx = resolve_skin_ref(data, skin_ref, skin_family);

		if (tex_idx >= 0 && tex_idx < parsed_textures.size()) {
			const Dictionary ptex = parsed_textures[tex_idx];
			tex_w = std::max(1.0, static_cast<double>(ptex.get("width", 1)));
			tex_h = std::max(1.0, static_cast<double>(ptex.get("height", 1)));
			is_flat_shade = (static_cast<int64_t>(ptex.get("flags", 0)) & TEX_FLATSHADE) != 0;
		}

		const int64_t tri_count = tris.size();
		PackedVector3Array verts;
		PackedVector3Array norms;
		PackedVector2Array uvs;
		PackedInt32Array indices;
		verts.resize(tri_count * 3);
		norms.resize(tri_count * 3);
		uvs.resize(tri_count * 3);
		indices.resize(tri_count * 3);
		PackedInt32Array bones_arr;
		PackedFloat32Array weights_arr;
		if (bone_count > 0) {
			bones_arr.resize(tri_count * 3 * 4);
			weights_arr.resize(tri_count * 3 * 4);
		}

		for (int64_t t = 0; t < tri_count; t++) {
			const Dictionary tri = tris[t];
			const Dictionary v0 = tri.get("v0", Dictionary());
			const Dictionary v1 = tri.get("v1", Dictionary());
			const Dictionary v2 = tri.get("v2", Dictionary());
			const Dictionary *ordered[3] = { &v0, &v1, &v2 };

			const int64_t base_v = t * 3;

			Vector3 flat_norm(0.0f, 1.0f, 0.0f);
			if (is_flat_shade) {
				const int64_t i0 = std::clamp<int64_t>(static_cast<int64_t>(v0.get("v", 0)), 0, bind_verts.size() - 1);
				const int64_t i1 = std::clamp<int64_t>(static_cast<int64_t>(v1.get("v", 0)), 0, bind_verts.size() - 1);
				const int64_t i2 = std::clamp<int64_t>(static_cast<int64_t>(v2.get("v", 0)), 0, bind_verts.size() - 1);
				const Vector3 p0 = bind_verts[i0];
				const Vector3 p1 = bind_verts[i1];
				const Vector3 p2 = bind_verts[i2];
				const Vector3 n_cand = (p2 - p0).cross(p1 - p0);
				if (n_cand.length_squared() > 0.000001) {
					flat_norm = n_cand.normalized();
				}
			}

			for (int64_t corner = 0; corner < 3; corner++) {
				const Dictionary &tv = *ordered[corner];
				const int64_t dst = base_v + corner;
				const int64_t vi = std::clamp<int64_t>(static_cast<int64_t>(tv.get("v", 0)), 0, bind_verts.size() - 1);
				verts[dst] = bind_verts[vi];

				if (is_flat_shade) {
					norms[dst] = flat_norm;
				} else if (!bind_norms.is_empty()) {
					const int64_t ni = std::clamp<int64_t>(static_cast<int64_t>(tv.get("n", 0)), 0, bind_norms.size() - 1);
					norms[dst] = bind_norms[ni];
				} else {
					norms[dst] = Vector3(0.0f, 1.0f, 0.0f);
				}

				uvs[dst] = Vector2(static_cast<float>(static_cast<double>(tv.get("s", 0)) / tex_w),
						static_cast<float>(static_cast<double>(tv.get("t", 0)) / tex_h));
				indices[dst] = static_cast<int32_t>(dst);

				if (bone_count > 0) {
					int64_t b_idx = vi < vert_bone_indices.size() ? static_cast<int64_t>(vert_bone_indices[vi]) : 0;
					b_idx = std::clamp<int64_t>(b_idx, 0, bone_count - 1);
					bones_arr[dst * 4] = static_cast<int32_t>(b_idx);
					weights_arr[dst * 4] = 1.0f;
				}
			}
		}

		Array arrays;
		arrays.resize(Mesh::ARRAY_MAX);
		arrays[Mesh::ARRAY_VERTEX] = verts;
		arrays[Mesh::ARRAY_NORMAL] = norms;
		arrays[Mesh::ARRAY_TEX_UV] = uvs;
		arrays[Mesh::ARRAY_INDEX] = indices;
		if (bone_count > 0) {
			arrays[Mesh::ARRAY_BONES] = bones_arr;
			arrays[Mesh::ARRAY_WEIGHTS] = weights_arr;
		}

		const int64_t surf_idx = array_mesh->get_surface_count();
		array_mesh->add_surface_from_arrays(Mesh::PRIMITIVE_TRIANGLES, arrays);

		Ref<StandardMaterial3D> mat;
		if (tex_idx >= 0 && tex_idx < materials.size()) {
			mat = materials[tex_idx];
		} else if (!materials.is_empty()) {
			mat = materials[0];
		}
		if (mat.is_valid()) {
			array_mesh->surface_set_material(surf_idx, mat);
		}
	}

	if (array_mesh->get_surface_count() == 0) {
		return Ref<ArrayMesh>();
	}
	return array_mesh;
}
