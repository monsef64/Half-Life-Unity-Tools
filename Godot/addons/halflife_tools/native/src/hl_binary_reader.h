#pragma once

#include <godot_cpp/classes/file_access.hpp>
#include <godot_cpp/variant/packed_byte_array.hpp>
#include <godot_cpp/variant/string.hpp>
#include <godot_cpp/variant/vector3.hpp>

#include <algorithm>
#include <cstdint>
#include <cstring>
#include <vector>

// Little-endian, bounds-checked binary reader mirroring the GDScript
// GoldSrcBinaryReader exactly (clamped seeks, zero-fill on overrun).

class HLBinaryReader {
	const uint8_t *data = nullptr;
	size_t length = 0;
	size_t pos = 0;
	std::vector<uint8_t> owned;

public:
	HLBinaryReader() = default;

	explicit HLBinaryReader(const godot::PackedByteArray &p_bytes) {
		const int64_t n = p_bytes.size();
		if (n > 0) {
			owned.assign(p_bytes.ptr(), p_bytes.ptr() + n);
			data = owned.data();
			length = static_cast<size_t>(n);
		}
	}

	static bool from_file(const godot::String &path, HLBinaryReader &out) {
		if (path.is_empty() || !godot::FileAccess::file_exists(path)) {
			return false;
		}
		godot::PackedByteArray bytes = godot::FileAccess::get_file_as_bytes(path);
		if (bytes.is_empty()) {
			return false;
		}
		out = HLBinaryReader(bytes);
		return true;
	}

	void seek(int64_t offset) {
		if (offset < 0) {
			pos = 0;
		} else if (static_cast<size_t>(offset) > length) {
			pos = length;
		} else {
			pos = static_cast<size_t>(offset);
		}
	}

	int64_t tell() const { return static_cast<int64_t>(pos); }
	int64_t size() const { return static_cast<int64_t>(length); }

	uint8_t read_u8() {
		if (pos + 1 > length) {
			pos = length;
			return 0;
		}
		return data[pos++];
	}

	int16_t read_i16() {
		if (pos + 2 > length) {
			pos = length;
			return 0;
		}
		int16_t v;
		memcpy(&v, data + pos, 2);
		pos += 2;
		return v;
	}

	uint16_t read_u16() {
		if (pos + 2 > length) {
			pos = length;
			return 0;
		}
		uint16_t v;
		memcpy(&v, data + pos, 2);
		pos += 2;
		return v;
	}

	int32_t read_i32() {
		if (pos + 4 > length) {
			pos = length;
			return 0;
		}
		int32_t v;
		memcpy(&v, data + pos, 4);
		pos += 4;
		return v;
	}

	uint32_t read_u32() {
		if (pos + 4 > length) {
			pos = length;
			return 0;
		}
		uint32_t v;
		memcpy(&v, data + pos, 4);
		pos += 4;
		return v;
	}

	float read_f32() {
		if (pos + 4 > length) {
			pos = length;
			return 0.0f;
		}
		float v;
		memcpy(&v, data + pos, 4);
		pos += 4;
		return v;
	}

	godot::Vector3 read_vec3() {
		// Sequential statements: C++ argument evaluation order is unspecified,
		// so Vector3(read_f32(), read_f32(), read_f32()) would read z,y,x on GCC.
		const float x = read_f32();
		const float y = read_f32();
		const float z = read_f32();
		return godot::Vector3(x, y, z);
	}

	godot::PackedByteArray read_bytes(int64_t count) {
		godot::PackedByteArray out;
		if (count <= 0 || pos >= length) {
			return out;
		}
		const size_t avail = std::min(static_cast<size_t>(count), length - pos);
		out.resize(static_cast<int64_t>(avail));
		memcpy(out.ptrw(), data + pos, avail);
		pos += avail;
		return out;
	}

	// Mirrors GDScript read_fixed_string: bytes until the first NUL, decoded per-byte
	// like String.get_string_from_ascii().
	godot::String read_fixed_string(int64_t byte_len) {
		godot::PackedByteArray raw = read_bytes(byte_len);
		int64_t nul = -1;
		for (int64_t i = 0; i < raw.size(); i++) {
			if (raw[i] == 0) {
				nul = i;
				break;
			}
		}
		const int64_t count = nul >= 0 ? nul : raw.size();
		godot::String s;
		for (int64_t i = 0; i < count; i++) {
			s += godot::String::chr(raw[i]);
		}
		return s;
	}
};
