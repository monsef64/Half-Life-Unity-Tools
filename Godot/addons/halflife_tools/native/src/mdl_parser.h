#pragma once

#include <godot_cpp/variant/dictionary.hpp>
#include <godot_cpp/variant/string.hpp>

// Native port of MdlV10Parser.parse_file — output Dictionary is identical.
// Returns an empty Dictionary on any failure (the GDScript wrapper falls back
// to the original GDScript parser, which reports the error).
godot::Dictionary hl_parse_mdl(const godot::String &path);
