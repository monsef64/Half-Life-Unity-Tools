#include "mdl_parser.h"

#include "hl_binary_reader.h"

#include <godot_cpp/classes/dir_access.hpp>
#include <godot_cpp/classes/file_access.hpp>
#include <godot_cpp/variant/packed_float32_array.hpp>
#include <godot_cpp/variant/packed_int32_array.hpp>

#include <cmath>
#include <cstdio>
#include <map>
#include <memory>
#include <vector>

using namespace godot;

namespace {

constexpr uint32_t MAGIC_IDST = 0x54534449; // "IDST"
constexpr uint32_t MAGIC_IDSQ = 0x51534449; // "IDSQ"
constexpr int64_t VERSION_GOLDSRC = 10;
constexpr int64_t MDL_ANIM_STRUCT_SIZE = 12;
constexpr int64_t SEQ_LOOPING = 1;

Array make_typed(uint32_t p_type) {
	Array a;
	a.set_typed(p_type, StringName(), Variant());
	return a;
}

// String.get_file()
String str_get_file(const String &p) {
	int64_t slash = -1;
	for (int64_t i = 0; i < p.length(); i++) {
		const char32_t c = p[i];
		if (c == '/' || c == '\\') {
			slash = i;
		}
	}
	return slash >= 0 ? p.substr(slash + 1) : p;
}

// String.get_basename() (applies get_file() first in Godot)
String str_get_basename(const String &p) {
	String f = str_get_file(p);
	int64_t dot = -1;
	for (int64_t i = 0; i < f.length(); i++) {
		if (f[i] == '.') {
			dot = i;
		}
	}
	if (dot <= 0) {
		return f;
	}
	return f.substr(0, dot);
}

// String.get_extension()
String str_get_extension(const String &p) {
	String f = str_get_file(p);
	int64_t dot = -1;
	for (int64_t i = 0; i < f.length(); i++) {
		if (f[i] == '.') {
			dot = i;
		}
	}
	if (dot < 0 || dot == f.length() - 1) {
		return "";
	}
	return f.substr(dot + 1);
}

// String.get_base_dir()
String str_get_base_dir(const String &p) {
	int64_t slash = -1;
	for (int64_t i = 0; i < p.length(); i++) {
		const char32_t c = p[i];
		if (c == '/' || c == '\\') {
			slash = i;
		}
	}
	if (slash < 0) {
		return "";
	}
	if (slash == 0) {
		return p.substr(0, 1);
	}
	return p.substr(0, slash);
}

String str_path_join(const String &base, const String &part) {
	if (base.is_empty()) {
		return part;
	}
	if (part.is_empty()) {
		return base;
	}
	const char32_t last = base[base.length() - 1];
	if (last == '/' || last == '\\') {
		return base + part;
	}
	return base + String("/") + part;
}

String str_to_lower(const String &p) {
	String out = p;
	out = out.to_lower();
	return out;
}

bool str_ends_with_ci(const String &p, const char *suffix) {
	const String s(suffix);
	if (p.length() < s.length()) {
		return false;
	}
	return p.substr(p.length() - s.length()).to_lower() == s;
}

String find_file_case_insensitive(String directory, const std::vector<String> &candidates) {
	if (directory.is_empty()) {
		directory = ".";
	}
	for (const String &cand : candidates) {
		const String exact = str_path_join(directory, cand);
		if (FileAccess::file_exists(exact)) {
			return exact;
		}
	}
	Ref<DirAccess> da = DirAccess::open(directory);
	if (da.is_null()) {
		return "";
	}
	const PackedStringArray files = da->get_files();
	for (const String &cand : candidates) {
		const String lower_cand = cand.to_lower();
		for (int64_t i = 0; i < files.size(); i++) {
			if (files[i].to_lower() == lower_cand) {
				return str_path_join(directory, files[i]);
			}
		}
	}
	return "";
}

String find_companion_texture_file(const String &main_file_path) {
	const String dir = str_get_base_dir(main_file_path);
	const String base = str_get_basename(main_file_path);
	const String ext = str_get_extension(main_file_path);
	const String dot_ext = ext.is_empty() ? String("") : String(".") + ext;
	std::vector<String> candidates;
	candidates.push_back(base + String("T") + dot_ext);
	candidates.push_back(base + String("t") + dot_ext);
	return find_file_case_insensitive(dir, candidates);
}

String find_companion_sequence_file(const String &main_file_path, int64_t group_index, const String &seq_group_name) {
	const String dir = str_get_base_dir(main_file_path);
	const String base = str_get_basename(main_file_path);
	const String ext = str_get_extension(main_file_path);
	const String dot_ext = ext.is_empty() ? String("") : String(".") + ext;

	char buf[512];
	snprintf(buf, sizeof(buf), "%s%02d%s", base.utf8().get_data(), static_cast<int>(group_index), dot_ext.utf8().get_data());
	std::vector<String> candidates;
	candidates.push_back(String::utf8(buf));

	if (!seq_group_name.is_empty()) {
		String flat = seq_group_name.replace("\\", "/");
		const String file_only = str_get_file(flat);
		if (!file_only.is_empty()) {
			candidates.push_back(file_only);
		}
	}
	return find_file_case_insensitive(dir, candidates);
}

Dictionary read_header(HLBinaryReader &r) {
	r.seek(0);
	Dictionary h;
	h["id"] = static_cast<int64_t>(r.read_u32());
	h["version"] = static_cast<int64_t>(r.read_i32());
	h["name"] = r.read_fixed_string(64);
	h["length"] = static_cast<int64_t>(r.read_i32());
	h["eye_position"] = r.read_vec3();
	h["min"] = r.read_vec3();
	h["max"] = r.read_vec3();
	h["bb_min"] = r.read_vec3();
	h["bb_max"] = r.read_vec3();
	h["flags"] = static_cast<int64_t>(r.read_i32());
	h["num_bones"] = static_cast<int64_t>(r.read_i32());
	h["bone_index"] = static_cast<int64_t>(r.read_i32());
	h["num_bone_controllers"] = static_cast<int64_t>(r.read_i32());
	h["bone_controller_index"] = static_cast<int64_t>(r.read_i32());
	h["num_hitboxes"] = static_cast<int64_t>(r.read_i32());
	h["hitbox_index"] = static_cast<int64_t>(r.read_i32());
	h["num_seq"] = static_cast<int64_t>(r.read_i32());
	h["seq_index"] = static_cast<int64_t>(r.read_i32());
	h["num_seq_groups"] = static_cast<int64_t>(r.read_i32());
	h["seq_group_index"] = static_cast<int64_t>(r.read_i32());
	h["num_textures"] = static_cast<int64_t>(r.read_i32());
	h["texture_index"] = static_cast<int64_t>(r.read_i32());
	h["texture_data_index"] = static_cast<int64_t>(r.read_i32());
	h["num_skin_ref"] = static_cast<int64_t>(r.read_i32());
	h["num_skin_families"] = static_cast<int64_t>(r.read_i32());
	h["skin_index"] = static_cast<int64_t>(r.read_i32());
	h["num_body_parts"] = static_cast<int64_t>(r.read_i32());
	h["body_part_index"] = static_cast<int64_t>(r.read_i32());
	h["num_attachments"] = static_cast<int64_t>(r.read_i32());
	h["attachment_index"] = static_cast<int64_t>(r.read_i32());
	h["sound_table"] = static_cast<int64_t>(r.read_i32());
	h["sound_index"] = static_cast<int64_t>(r.read_i32());
	h["sound_groups"] = static_cast<int64_t>(r.read_i32());
	h["sound_group_index"] = static_cast<int64_t>(r.read_i32());
	h["num_transitions"] = static_cast<int64_t>(r.read_i32());
	h["transition_index"] = static_cast<int64_t>(r.read_i32());
	return h;
}

Array read_bones(HLBinaryReader &r, int64_t offset, int64_t count) {
	Array bones = make_typed(Variant::DICTIONARY);
	if (count <= 0 || offset <= 0) {
		return bones;
	}
	r.seek(offset);
	for (int64_t i = 0; i < count; i++) {
		Dictionary b;
		b["name"] = r.read_fixed_string(32);
		b["parent"] = static_cast<int64_t>(r.read_i32());
		b["flags"] = static_cast<int64_t>(r.read_i32());
		Array ctrls = make_typed(Variant::INT);
		for (int c = 0; c < 6; c++) {
			ctrls.append(static_cast<int64_t>(r.read_i32()));
		}
		b["bone_controller"] = ctrls;
		Array values = make_typed(Variant::FLOAT);
		for (int c = 0; c < 6; c++) {
			values.append(static_cast<double>(r.read_f32()));
		}
		b["value"] = values;
		Array scales = make_typed(Variant::FLOAT);
		for (int c = 0; c < 6; c++) {
			scales.append(static_cast<double>(r.read_f32()));
		}
		b["scale"] = scales;
		bones.append(b);
	}
	return bones;
}

Array read_bone_controllers(HLBinaryReader &r, int64_t offset, int64_t count) {
	Array list = make_typed(Variant::DICTIONARY);
	if (count <= 0 || offset <= 0) {
		return list;
	}
	r.seek(offset);
	for (int64_t i = 0; i < count; i++) {
		Dictionary d;
		d["bone"] = static_cast<int64_t>(r.read_i32());
		d["type"] = static_cast<int64_t>(r.read_i32());
		d["start"] = static_cast<double>(r.read_f32());
		d["end"] = static_cast<double>(r.read_f32());
		d["rest"] = static_cast<int64_t>(r.read_i32());
		d["index"] = static_cast<int64_t>(r.read_i32());
		list.append(d);
	}
	return list;
}

Array read_hitboxes(HLBinaryReader &r, int64_t offset, int64_t count) {
	Array list = make_typed(Variant::DICTIONARY);
	if (count <= 0 || offset <= 0) {
		return list;
	}
	r.seek(offset);
	for (int64_t i = 0; i < count; i++) {
		Dictionary d;
		d["bone"] = static_cast<int64_t>(r.read_i32());
		d["group"] = static_cast<int64_t>(r.read_i32());
		d["bb_min"] = r.read_vec3();
		d["bb_max"] = r.read_vec3();
		list.append(d);
	}
	return list;
}

Array read_sequence_descs(HLBinaryReader &r, int64_t offset, int64_t count) {
	Array list = make_typed(Variant::DICTIONARY);
	if (count <= 0 || offset <= 0) {
		return list;
	}
	r.seek(offset);
	for (int64_t i = 0; i < count; i++) {
		Dictionary d;
		d["label"] = r.read_fixed_string(32);
		d["fps"] = static_cast<double>(r.read_f32());
		d["flags"] = static_cast<int64_t>(r.read_i32());
		d["activity"] = static_cast<int64_t>(r.read_i32());
		d["act_weight"] = static_cast<int64_t>(r.read_i32());
		d["num_events"] = static_cast<int64_t>(r.read_i32());
		d["event_index"] = static_cast<int64_t>(r.read_i32());
		d["num_frames"] = static_cast<int64_t>(r.read_i32());
		d["num_pivots"] = static_cast<int64_t>(r.read_i32());
		d["pivot_index"] = static_cast<int64_t>(r.read_i32());
		d["motion_type"] = static_cast<int64_t>(r.read_i32());
		d["motion_bone"] = static_cast<int64_t>(r.read_i32());
		d["linear_movement"] = r.read_vec3();
		d["automove_pos_index"] = static_cast<int64_t>(r.read_i32());
		d["automove_angle_index"] = static_cast<int64_t>(r.read_i32());
		d["bb_min"] = r.read_vec3();
		d["bb_max"] = r.read_vec3();
		d["num_blends"] = static_cast<int64_t>(r.read_i32());
		d["anim_index"] = static_cast<int64_t>(r.read_i32());
		Array blend_type = make_typed(Variant::INT);
		blend_type.append(static_cast<int64_t>(r.read_i32()));
		blend_type.append(static_cast<int64_t>(r.read_i32()));
		d["blend_type"] = blend_type;
		Array blend_start = make_typed(Variant::FLOAT);
		blend_start.append(static_cast<double>(r.read_f32()));
		blend_start.append(static_cast<double>(r.read_f32()));
		d["blend_start"] = blend_start;
		Array blend_end = make_typed(Variant::FLOAT);
		blend_end.append(static_cast<double>(r.read_f32()));
		blend_end.append(static_cast<double>(r.read_f32()));
		d["blend_end"] = blend_end;
		d["blend_parent"] = static_cast<int64_t>(r.read_i32());
		d["seq_group"] = static_cast<int64_t>(r.read_i32());
		d["entry_node"] = static_cast<int64_t>(r.read_i32());
		d["exit_node"] = static_cast<int64_t>(r.read_i32());
		d["node_flags"] = static_cast<int64_t>(r.read_i32());
		d["next_seq"] = static_cast<int64_t>(r.read_i32());
		list.append(d);
	}
	return list;
}

Array read_sequence_groups(HLBinaryReader &r, int64_t offset, int64_t count) {
	Array list = make_typed(Variant::DICTIONARY);
	if (count <= 0 || offset <= 0) {
		return list;
	}
	r.seek(offset);
	for (int64_t i = 0; i < count; i++) {
		Dictionary d;
		d["label"] = r.read_fixed_string(32);
		d["name"] = r.read_fixed_string(64);
		d["unused1"] = static_cast<int64_t>(r.read_i32());
		d["unused2"] = static_cast<int64_t>(r.read_i32());
		list.append(d);
	}
	return list;
}

Array read_texture_infos(HLBinaryReader &r, int64_t offset, int64_t count) {
	Array list = make_typed(Variant::DICTIONARY);
	if (count <= 0 || offset <= 0) {
		return list;
	}
	r.seek(offset);
	for (int64_t i = 0; i < count; i++) {
		Dictionary d;
		d["name"] = r.read_fixed_string(64);
		d["flags"] = static_cast<int64_t>(r.read_i32());
		d["width"] = static_cast<int64_t>(r.read_i32());
		d["height"] = static_cast<int64_t>(r.read_i32());
		d["index"] = static_cast<int64_t>(r.read_i32());
		list.append(d);
	}
	return list;
}

Array read_body_part_infos(HLBinaryReader &r, int64_t offset, int64_t count) {
	Array list = make_typed(Variant::DICTIONARY);
	if (count <= 0 || offset <= 0) {
		return list;
	}
	r.seek(offset);
	for (int64_t i = 0; i < count; i++) {
		Dictionary d;
		d["name"] = r.read_fixed_string(64);
		d["num_models"] = static_cast<int64_t>(r.read_i32());
		d["base"] = static_cast<int64_t>(r.read_i32());
		d["model_index"] = static_cast<int64_t>(r.read_i32());
		list.append(d);
	}
	return list;
}

Array read_attachments(HLBinaryReader &r, int64_t offset, int64_t count) {
	Array list = make_typed(Variant::DICTIONARY);
	if (count <= 0 || offset <= 0) {
		return list;
	}
	r.seek(offset);
	for (int64_t i = 0; i < count; i++) {
		Dictionary d;
		d["name"] = r.read_fixed_string(32);
		d["type"] = static_cast<int64_t>(r.read_i32());
		d["bone"] = static_cast<int64_t>(r.read_i32());
		d["org"] = r.read_vec3();
		d["vector0"] = r.read_vec3();
		d["vector1"] = r.read_vec3();
		d["vector2"] = r.read_vec3();
		list.append(d);
	}
	return list;
}

Dictionary parse_single_texture(HLBinaryReader &r, const Dictionary &tex) {
	const int64_t w = tex["width"];
	const int64_t h = tex["height"];
	const int64_t pixel_count = std::max<int64_t>(0, w * h);
	if (pixel_count == 0 || static_cast<int64_t>(tex["index"]) <= 0) {
		Dictionary out;
		out["name"] = tex["name"];
		out["width"] = w;
		out["height"] = h;
		out["flags"] = tex["flags"];
		out["rgb_pixels"] = PackedByteArray();
		out["palette_indices"] = PackedByteArray();
		return out;
	}

	r.seek(tex["index"]);
	PackedByteArray indices = r.read_bytes(pixel_count);
	PackedByteArray palette = r.read_bytes(256 * 3);
	PackedByteArray rgb;
	rgb.resize(pixel_count * 3);

	const int64_t pal_len = palette.size();
	const int64_t n = std::min(pixel_count, indices.size());
	for (int64_t i = 0; i < n; i++) {
		const int64_t pal_ofs = static_cast<int64_t>(indices[i]) * 3;
		if (pal_ofs + 2 < pal_len) {
			rgb[i * 3] = palette[pal_ofs];
			rgb[i * 3 + 1] = palette[pal_ofs + 1];
			rgb[i * 3 + 2] = palette[pal_ofs + 2];
		}
	}

	Dictionary out;
	out["name"] = tex["name"];
	out["width"] = w;
	out["height"] = h;
	out["flags"] = tex["flags"];
	out["rgb_pixels"] = rgb;
	out["palette_indices"] = indices;
	return out;
}

Array parse_textures(HLBinaryReader &reader, const Dictionary &header, Array tex_infos,
		const String &file_path, Array external_files) {
	HLBinaryReader *tex_reader = &reader;
	std::unique_ptr<HLBinaryReader> ext_reader;

	if (tex_infos.is_empty() && static_cast<int64_t>(header["num_textures"]) == 0 && !file_path.is_empty()) {
		const String ext_path = find_companion_texture_file(file_path);
		if (!ext_path.is_empty()) {
			auto candidate = std::make_unique<HLBinaryReader>();
			if (HLBinaryReader::from_file(ext_path, *candidate)) {
				external_files.append(ext_path);
				const Dictionary ext_header = read_header(*candidate);
				if (static_cast<int64_t>(ext_header["id"]) == static_cast<int64_t>(MAGIC_IDST) &&
						static_cast<int64_t>(ext_header["version"]) == VERSION_GOLDSRC) {
					ext_reader = std::move(candidate);
					tex_reader = ext_reader.get();
					tex_infos = read_texture_infos(*tex_reader,
							static_cast<int64_t>(ext_header["texture_index"]),
							static_cast<int64_t>(ext_header["num_textures"]));
				}
			}
		}
	}

	Array parsed = make_typed(Variant::DICTIONARY);
	for (int64_t i = 0; i < tex_infos.size(); i++) {
		parsed.append(parse_single_texture(*tex_reader, tex_infos[i]));
	}
	return parsed;
}

Array decode_triangle_commands(HLBinaryReader &r) {
	Array triangles = make_typed(Variant::DICTIONARY);
	while (r.tell() + 2 <= r.size()) {
		const int16_t cmd = r.read_i16();
		if (cmd == 0) {
			break;
		}
		const bool is_strip = cmd > 0;
		const int64_t count = cmd < 0 ? -static_cast<int64_t>(cmd) : static_cast<int64_t>(cmd);

		struct Corner {
			int64_t v, n, s, t;
		};
		std::vector<Corner> verts(static_cast<size_t>(count));
		for (int64_t i = 0; i < count; i++) {
			verts[i] = { r.read_i16(), r.read_i16(), r.read_i16(), r.read_i16() };
		}

		auto make_tri = [&](const Corner &a, const Corner &b, const Corner &c) {
			Dictionary da;
			da["v"] = a.v;
			da["n"] = a.n;
			da["s"] = a.s;
			da["t"] = a.t;
			Dictionary db;
			db["v"] = b.v;
			db["n"] = b.n;
			db["s"] = b.s;
			db["t"] = b.t;
			Dictionary dc;
			dc["v"] = c.v;
			dc["n"] = c.n;
			dc["s"] = c.s;
			dc["t"] = c.t;
			Dictionary tri;
			tri["v0"] = da;
			tri["v1"] = db;
			tri["v2"] = dc;
			triangles.append(tri);
		};

		if (is_strip) {
			for (int64_t i = 2; i < count; i++) {
				if ((i & 1) == 0) {
					make_tri(verts[i - 2], verts[i - 1], verts[i]);
				} else {
					make_tri(verts[i], verts[i - 1], verts[i - 2]);
				}
			}
		} else {
			for (int64_t i = 2; i < count; i++) {
				make_tri(verts[0], verts[i - 1], verts[i]);
			}
		}
	}
	return triangles;
}

Array read_model_infos(HLBinaryReader &r, int64_t offset, int64_t count) {
	Array list = make_typed(Variant::DICTIONARY);
	if (count <= 0 || offset <= 0) {
		return list;
	}
	r.seek(offset);
	for (int64_t i = 0; i < count; i++) {
		Dictionary d;
		d["name"] = r.read_fixed_string(64);
		d["type"] = static_cast<int64_t>(r.read_i32());
		d["bounding_radius"] = static_cast<double>(r.read_f32());
		d["num_mesh"] = static_cast<int64_t>(r.read_i32());
		d["mesh_index"] = static_cast<int64_t>(r.read_i32());
		d["num_verts"] = static_cast<int64_t>(r.read_i32());
		d["vert_info_index"] = static_cast<int64_t>(r.read_i32());
		d["vert_index"] = static_cast<int64_t>(r.read_i32());
		d["num_norms"] = static_cast<int64_t>(r.read_i32());
		d["norm_info_index"] = static_cast<int64_t>(r.read_i32());
		d["norm_index"] = static_cast<int64_t>(r.read_i32());
		d["num_groups"] = static_cast<int64_t>(r.read_i32());
		d["group_index"] = static_cast<int64_t>(r.read_i32());
		list.append(d);
	}
	return list;
}

Array read_mesh_infos(HLBinaryReader &r, int64_t offset, int64_t count) {
	Array list = make_typed(Variant::DICTIONARY);
	if (count <= 0 || offset <= 0) {
		return list;
	}
	r.seek(offset);
	for (int64_t i = 0; i < count; i++) {
		Dictionary d;
		d["num_tris"] = static_cast<int64_t>(r.read_i32());
		d["tri_index"] = static_cast<int64_t>(r.read_i32());
		d["skin_ref"] = static_cast<int64_t>(r.read_i32());
		d["num_norms"] = static_cast<int64_t>(r.read_i32());
		d["norm_index"] = static_cast<int64_t>(r.read_i32());
		list.append(d);
	}
	return list;
}

Dictionary parse_model(HLBinaryReader &reader, const Dictionary &model) {
	Array vertices = make_typed(Variant::VECTOR3);
	if (static_cast<int64_t>(model["num_verts"]) > 0 && static_cast<int64_t>(model["vert_index"]) > 0) {
		reader.seek(model["vert_index"]);
		const int64_t n = model["num_verts"];
		for (int64_t i = 0; i < n; i++) {
			vertices.append(reader.read_vec3());
		}
	}

	Array normals = make_typed(Variant::VECTOR3);
	if (static_cast<int64_t>(model["num_norms"]) > 0 && static_cast<int64_t>(model["norm_index"]) > 0) {
		reader.seek(model["norm_index"]);
		const int64_t n = model["num_norms"];
		for (int64_t i = 0; i < n; i++) {
			normals.append(reader.read_vec3());
		}
	}

	PackedByteArray vert_bone_indices;
	if (static_cast<int64_t>(model["num_verts"]) > 0 && static_cast<int64_t>(model["vert_info_index"]) > 0) {
		reader.seek(model["vert_info_index"]);
		vert_bone_indices = reader.read_bytes(model["num_verts"]);
	}

	PackedByteArray norm_bone_indices;
	if (static_cast<int64_t>(model["num_norms"]) > 0 && static_cast<int64_t>(model["norm_info_index"]) > 0) {
		reader.seek(model["norm_info_index"]);
		norm_bone_indices = reader.read_bytes(model["num_norms"]);
	}

	const Array mesh_infos = read_mesh_infos(reader,
			static_cast<int64_t>(model["mesh_index"]),
			static_cast<int64_t>(model["num_mesh"]));
	Array parsed_meshes = make_typed(Variant::DICTIONARY);
	for (int64_t i = 0; i < mesh_infos.size(); i++) {
		const Dictionary m_info = mesh_infos[i];
		reader.seek(m_info["tri_index"]);
		Dictionary md;
		md["info"] = m_info;
		md["triangles"] = decode_triangle_commands(reader);
		parsed_meshes.append(md);
	}

	Dictionary out;
	out["name"] = model["name"];
	out["info"] = model;
	out["vertices"] = vertices;
	out["normals"] = normals;
	out["vert_bone_indices"] = vert_bone_indices;
	out["norm_bone_indices"] = norm_bone_indices;
	out["meshes"] = parsed_meshes;
	return out;
}

Array parse_body_parts(HLBinaryReader &reader, const Array &bp_infos) {
	Array result = make_typed(Variant::DICTIONARY);
	for (int64_t i = 0; i < bp_infos.size(); i++) {
		const Dictionary bp_info = bp_infos[i];
		const Array model_infos = read_model_infos(reader,
				static_cast<int64_t>(bp_info["model_index"]),
				static_cast<int64_t>(bp_info["num_models"]));
		Array parsed_models = make_typed(Variant::DICTIONARY);
		for (int64_t m = 0; m < model_infos.size(); m++) {
			parsed_models.append(parse_model(reader, model_infos[m]));
		}
		Dictionary bd;
		bd["name"] = bp_info["name"];
		bd["base"] = bp_info["base"];
		bd["models"] = parsed_models;
		result.append(bd);
	}
	return result;
}

Array read_sequence_events(HLBinaryReader &r, const Dictionary &seq) {
	Array events = make_typed(Variant::DICTIONARY);
	if (static_cast<int64_t>(seq["num_events"]) <= 0 || static_cast<int64_t>(seq["event_index"]) <= 0) {
		return events;
	}
	r.seek(seq["event_index"]);
	const int64_t n = seq["num_events"];
	for (int64_t i = 0; i < n; i++) {
		Dictionary d;
		d["frame"] = static_cast<int64_t>(r.read_i32());
		d["event_id"] = static_cast<int64_t>(r.read_i32());
		d["type"] = static_cast<int64_t>(r.read_i32());
		d["options"] = r.read_fixed_string(64);
		events.append(d);
	}
	return events;
}

Array decompress_animation(HLBinaryReader &reader, const Dictionary &seq, int64_t num_bones) {
	const int64_t num_frames = seq["num_frames"];

	// frames: untyped Array of (untyped) Arrays of {pos, rot} Dictionaries — matches GDScript.
	Array frames;
	frames.resize(num_frames);
	for (int64_t f = 0; f < num_frames; f++) {
		Array bone_arr;
		bone_arr.resize(num_bones);
		frames[f] = bone_arr;
	}

	const int64_t anim_base = seq["anim_index"];
	for (int64_t bone = 0; bone < num_bones; bone++) {
		const int64_t anim_struct_ofs = anim_base + bone * MDL_ANIM_STRUCT_SIZE;
		reader.seek(anim_struct_ofs);
		int64_t offsets[6];
		for (int ch = 0; ch < 6; ch++) {
			offsets[ch] = reader.read_u16();
		}

		std::vector<float> pos_vals(static_cast<size_t>(num_frames) * 3, 0.0f);
		std::vector<float> rot_vals(static_cast<size_t>(num_frames) * 3, 0.0f);

		for (int ch = 0; ch < 6; ch++) {
			const int64_t ch_ofs = offsets[ch];
			if (ch_ofs == 0) {
				continue;
			}
			reader.seek(anim_struct_ofs + ch_ofs);
			int64_t frame = 0;
			while (frame < num_frames && reader.tell() + 2 <= reader.size()) {
				const int64_t valid = reader.read_u8();
				const int64_t total = reader.read_u8();
				if (total == 0) {
					break;
				}
				const int64_t valid_count = std::min(valid, total);
				int64_t last_val = 0;
				for (int64_t j = 0; j < total; j++) {
					if (frame >= num_frames) {
						break;
					}
					if (j < valid_count) {
						last_val = reader.read_i16();
					}
					if (ch < 3) {
						pos_vals[frame * 3 + ch] = static_cast<float>(last_val);
					} else {
						rot_vals[frame * 3 + (ch - 3)] = static_cast<float>(last_val);
					}
					frame++;
				}
			}
		}

		for (int64_t f = 0; f < num_frames; f++) {
			Array bone_arr = frames[f];
			Dictionary d;
			d["pos"] = Vector3(pos_vals[f * 3], pos_vals[f * 3 + 1], pos_vals[f * 3 + 2]);
			d["rot"] = Vector3(rot_vals[f * 3], rot_vals[f * 3 + 1], rot_vals[f * 3 + 2]);
			bone_arr[bone] = d;
			frames[f] = bone_arr;
		}
	}

	return frames;
}

Array parse_sequences(HLBinaryReader &reader, const Array &seq_descs, const Array &seq_groups,
		int64_t num_bones, const String &file_path, Array external_files) {
	Array result = make_typed(Variant::DICTIONARY);
	if (seq_descs.is_empty()) {
		return result;
	}

	std::map<int64_t, std::shared_ptr<HLBinaryReader>> external_readers;

	for (int64_t s = 0; s < seq_descs.size(); s++) {
		const Dictionary seq = seq_descs[s];
		String seq_name = seq["label"];
		if (seq_name.is_empty()) {
			seq_name = String("sequence_") + String::num_int64(s);
		}
		const bool is_looping = (static_cast<int64_t>(seq["flags"]) & SEQ_LOOPING) != 0;
		const Array events = read_sequence_events(reader, seq);

		if (static_cast<int64_t>(seq["num_frames"]) <= 0 || num_bones <= 0) {
			Dictionary rd;
			rd["name"] = seq_name;
			rd["descriptor"] = seq;
			rd["fps"] = seq["fps"];
			rd["num_frames"] = static_cast<int64_t>(0);
			rd["is_looping"] = is_looping;
			rd["bone_frames"] = Array();
			rd["events"] = events;
			result.append(rd);
			continue;
		}

		HLBinaryReader *anim_reader = &reader;
		const int64_t seq_group = seq["seq_group"];
		if (seq_group > 0) {
			auto it = external_readers.find(seq_group);
			if (it != external_readers.end()) {
				anim_reader = it->second.get();
			} else {
				String sg_name;
				if (seq_group < seq_groups.size()) {
					const Dictionary sg = seq_groups[seq_group];
					sg_name = sg["name"];
				}
				String ext_path;
				if (!file_path.is_empty()) {
					ext_path = find_companion_sequence_file(file_path, seq_group, sg_name);
				}
				std::shared_ptr<HLBinaryReader> opened;
				if (!ext_path.is_empty()) {
					auto candidate = std::make_shared<HLBinaryReader>();
					if (HLBinaryReader::from_file(ext_path, *candidate)) {
						opened = candidate;
						external_files.append(ext_path);
					}
				}
				external_readers[seq_group] = opened;
				anim_reader = opened.get();
			}
		}

		Dictionary rd;
		rd["name"] = seq_name;
		rd["descriptor"] = seq;
		rd["fps"] = seq["fps"];

		if (anim_reader == nullptr) {
			rd["num_frames"] = static_cast<int64_t>(0);
			rd["is_looping"] = is_looping;
			rd["bone_frames"] = Array();
			rd["events"] = events;
			result.append(rd);
			continue;
		}

		rd["num_frames"] = seq["num_frames"];
		rd["is_looping"] = is_looping;
		rd["bone_frames"] = decompress_animation(*anim_reader, seq, num_bones);
		rd["events"] = events;
		result.append(rd);
	}

	return result;
}

PackedInt32Array read_skin_ref_table(HLBinaryReader &r, const Dictionary &header) {
	const int64_t count = static_cast<int64_t>(header["num_skin_ref"]) * static_cast<int64_t>(header["num_skin_families"]);
	PackedInt32Array arr;
	if (count <= 0 || static_cast<int64_t>(header["skin_index"]) <= 0) {
		return arr;
	}
	r.seek(header["skin_index"]);
	arr.resize(count);
	for (int64_t i = 0; i < count; i++) {
		arr[i] = r.read_i16();
	}
	return arr;
}

} // namespace

Dictionary hl_parse_mdl(const String &path) {
	HLBinaryReader reader;
	if (!HLBinaryReader::from_file(path, reader)) {
		return Dictionary();
	}

	const Dictionary header = read_header(reader);
	const int64_t id = header["id"];
	if (id == static_cast<int64_t>(MAGIC_IDSQ)) {
		Dictionary out;
		out["header"] = header;
		out["is_sequence_group_file"] = true;
		out["model_name"] = header["name"];
		out["bones"] = make_typed(Variant::DICTIONARY);
		out["bone_controllers"] = make_typed(Variant::DICTIONARY);
		out["hitboxes"] = make_typed(Variant::DICTIONARY);
		out["attachments"] = make_typed(Variant::DICTIONARY);
		out["textures"] = make_typed(Variant::DICTIONARY);
		out["body_parts"] = make_typed(Variant::DICTIONARY);
		out["sequences"] = make_typed(Variant::DICTIONARY);
		out["skin_ref_table"] = PackedInt32Array();
		out["num_skin_ref"] = static_cast<int64_t>(0);
		out["num_skin_families"] = static_cast<int64_t>(0);
		out["external_files"] = make_typed(Variant::STRING);
		return out;
	}

	if (id != static_cast<int64_t>(MAGIC_IDST)) {
		return Dictionary();
	}
	if (static_cast<int64_t>(header["version"]) != VERSION_GOLDSRC) {
		return Dictionary();
	}

	Array external_files = make_typed(Variant::STRING);
	const Array bones = read_bones(reader, header["bone_index"], header["num_bones"]);
	const Array bone_controllers = read_bone_controllers(reader, header["bone_controller_index"], header["num_bone_controllers"]);
	const Array hitboxes = read_hitboxes(reader, header["hitbox_index"], header["num_hitboxes"]);
	const Array seq_descs = read_sequence_descs(reader, header["seq_index"], header["num_seq"]);
	const Array seq_groups = read_sequence_groups(reader, header["seq_group_index"], header["num_seq_groups"]);
	Array tex_infos = read_texture_infos(reader, header["texture_index"], header["num_textures"]);
	const Array bp_infos = read_body_part_infos(reader, header["body_part_index"], header["num_body_parts"]);
	const Array attachments = read_attachments(reader, header["attachment_index"], header["num_attachments"]);

	const Array textures = parse_textures(reader, header, tex_infos, path, external_files);
	const Array body_parts = parse_body_parts(reader, bp_infos);
	const Array sequences = parse_sequences(reader, seq_descs, seq_groups, bones.size(), path, external_files);
	const PackedInt32Array skin_ref_table = read_skin_ref_table(reader, header);

	String model_name = header["name"];
	if (model_name.is_empty() && !path.is_empty()) {
		model_name = str_get_basename(str_get_file(path));
	}

	Dictionary out;
	out["header"] = header;
	out["is_sequence_group_file"] = false;
	out["model_name"] = model_name;
	out["bones"] = bones;
	out["bone_controllers"] = bone_controllers;
	out["hitboxes"] = hitboxes;
	out["attachments"] = attachments;
	out["textures"] = textures;
	out["body_parts"] = body_parts;
	out["sequences"] = sequences;
	out["skin_ref_table"] = skin_ref_table;
	out["num_skin_ref"] = header["num_skin_ref"];
	out["num_skin_families"] = header["num_skin_families"];
	out["external_files"] = external_files;
	return out;
}
