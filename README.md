# Half-Life-Unity-Tools

Modular Unity plugins and tools for recreating Half-Life multiplayer.

Each Unity plugin lives in its own self-contained folder under `Plugins/` with independent `.asmdef` assemblies and a `package.json` manifest. A Godot 4 addon lives in [`Godot/addons/halflife_tools`](Godot/addons/halflife_tools).

## Unity Plugins

| Plugin | Folder | Description |
| --- | --- | --- |
| **MDL Player Importer** | [`Plugins/MdlPlayerImporter`](Plugins/MdlPlayerImporter) | Imports GoldSrc (Half-Life 1) `.mdl` v10 player models with skeletal animations, hitboxes, attachments, bodygroups, optional **`p_weapons`** & first-person **`v_weapons`**, **MDL Import Settings**, **Player Setup** (`Root > PlayerModel` at `Y=1` + `v_weapons` Camera), **Skin Swapper** (bone-safe skin switching on `Root`), and **Legacy Diffuse** materials. |
| **BSP Map Importer** | [`Plugins/BspMapImporter`](Plugins/BspMapImporter) | Imports GoldSrc (Half-Life 1) `.bsp` v30 maps with exact baked lightmaps, embedded/external WAD3 textures, 6-sided skyboxes, light brushes, occlusion chunks, entities (with optional **Include Bsp Entity script**, off by default), **Half-Life Tools > Settings**, and **Half-Life Tools > BSP Map Import Settings**. |

## Unity Version Compatibility

- **Minimum: Unity 2018.4 LTS** (targets **Unity 2018.4.36f1**, the final 2018.4 patch release; every Unity API used by the plugins was verified against the Unity 2018.4 C# reference source) — the plugins also work on newer Unity versions (2019.x / 2020.3 LTS and later).
- **Built-in Render Pipeline** only (no URP/HDRP): the shaders (`HalfLifeTools/GoldSrc Lightmapped`, `... Cutout`, `Skybox/6 Sided`, `Legacy Shaders/...`) are built-in RP shaders.
- **Scripting Runtime Version must be `.NET 4.x Equivalent`** (Project Settings > Player > Other Settings). The plugins use C# 7.x syntax (local functions, `out var`, ...), which does not compile on the deprecated `.NET 3.5` runtime. In 2018.4 this is the default for new projects; if your project still uses `.NET 3.5`, switch it and let Unity restart.

## Installing in Unity

### Unity 2018.4 (recommended): copy into `Assets/`

Copy the specific plugin folder from `Plugins/<PluginName>` directly into your Unity project's `Assets/` folder (e.g. `Assets/Plugins/BspMapImporter`). Unity 2018.4's Package Manager does not support git URLs, so copying the folder is the supported install method on 2018.4.

### Unity 2019.3 and newer: Unity Package Manager (git URL)

Install any Unity plugin individually via Unity Package Manager (**Add package from git URL...**) using the `?path=` query parameter:

```
https://github.com/monsef64/Half-Life-Unity-Tools.git?path=/Plugins/MdlPlayerImporter
```

```
https://github.com/monsef64/Half-Life-Unity-Tools.git?path=/Plugins/BspMapImporter
```

## Godot 4 Addon

The Godot 4.2+ addon is at [`Godot/addons/halflife_tools`](Godot/addons/halflife_tools) with feature parity to the Unity plugins (`.mdl` / `.bsp` importers, **`p_weapons` & `v_weapons`**, **Player Setup**, **Skin Swapper**, import settings) and ships with an optional **C++ GDExtension** (Linux + Windows x86_64 binaries included) that accelerates `.mdl` parsing and mesh building (~10–30% overall, more on the numeric sub-loops), with automatic fallback to pure GDScript. To install, copy `Godot/addons/halflife_tools` into your project's `res://addons/` folder and enable **Half-Life Tools** in **Project Settings > Plugins**. See the [addon README](Godot/addons/halflife_tools/README.md) for details.

## License

MIT — see [LICENSE](LICENSE).
