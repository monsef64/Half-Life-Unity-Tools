# Half-Life Tools — native GDExtension sources

C++ implementations of the hot GoldSrc MDL paths, used automatically by the GDScript
wrappers in `core/` (native first, silent fallback to GDScript on any failure):

| Source | Port of |
| --- | --- |
| `src/mdl_parser.cpp` | `core/mdl_v10_parser.gd` (`parse_file` — full v10 layout: bones, sequences + RLE animation decompression, external `*T`/`NN` companions, textures, body parts, skin families) |
| `src/mdl_mesh_builder.cpp` | `core/mdl_player_model_builder.gd::_build_single_model_mesh` (skinned `ArrayMesh`, GoldSrc→Godot axis/scale conversion, flat-shade normals, skin-family remap) |
| `src/hl_native.cpp`, `src/register_types.cpp` | `HLToolsNative` class registration + `halflife_tools_init` entry point |

Output is compared for deep equality against the GDScript implementations by an
A/B test (`test.gd` pattern: direct native call vs `_force_gdscript`), so the two
implementations are held to identical results.

## Requirements

- Python 3 and SCons (`pip install scons`)
- [godot-cpp](https://github.com/godotengine/godot-cpp) checked out at the tag matching
  your minimum Godot version — these binaries are built from `godot-4.2-stable`
- Linux builds: `g++`
- Windows builds: MinGW-w64 `g++` on Windows, **or** cross-compiled from Linux

## Build

```sh
# 1) godot-cpp (once per platform/target combination)
git clone -b godot-4.2-stable https://github.com/godotengine/godot-cpp.git /tmp/godot-cpp
cd /tmp/godot-cpp
scons platform=linux   target=template_debug        # + template_release
scons platform=windows target=template_debug        # + template_release

# 2) this extension (outputs to ../gdextension/bin/)
cd Godot/addons/halflife_tools/native
scons godot_cpp=/tmp/godot-cpp platform=linux   target=template_debug
scons godot_cpp=/tmp/godot-cpp platform=linux   target=template_release
scons godot_cpp=/tmp/godot-cpp platform=windows target=template_debug
scons godot_cpp=/tmp/godot-cpp platform=windows target=template_release
```

`godot_cpp` may also be given via the `GODOT_CPP` environment variable; without either,
a sibling `godot-cpp/` checkout is expected.

### Cross-compiling Windows from Linux

godot-cpp's MinGW cross path looks for `x86_64-w64-mingw32-{g++,gcc,ar,ranlib}` on
`PATH`. If you don't have MinGW installed, thin wrappers around the `ziglang` pip
package work (zig bundles the mingw sysroot — no extra downloads):

```sh
pip install ziglang
mkdir -p ~/mingw-bin
printf '#!/bin/bash\nexec python3 -m ziglang c++ -target x86_64-windows-gnu "$@"\n' > ~/mingw-bin/x86_64-w64-mingw32-g++ chmod +x ~/mingw-bin/*
# The gcc/ar/ranlib wrappers are analogous (zig cc / system ar / system ranlib).
export PATH=~/mingw-bin:$PATH
```

Two practical notes (already handled by the wrappers used to build the shipped
binaries): filter the gcc-only flag `-fno-gnu-unique`, remap SCons `.os` object
inputs to `.o` for zig's linker driver, and export `ZIG_GLOBAL_CACHE_DIR` /
`ZIG_LOCAL_CACHE_DIR` when no home directory is available.

## Layout

```
native/
  SConstruct              build file (SCons + godot-cpp)
  src/                    C++ sources
gdextension/
  halflife_tools.gdextension   entry symbol + per-platform library table
  bin/                    prebuilt .so / .dll (linux + windows, debug + release)
```
