# Half-Life Tools for Godot 4

Pure GDScript Godot 4.2+ addon that imports GoldSrc (Half-Life 1) `.mdl` v10 models and `.bsp` v30 maps with full feature parity to the Unity plugins.

## Features

### GoldSrc MDL v10 Model Importer
- Parses `IDST` v10 `.mdl` files, companion `*T.mdl` texture files, and external `*01.mdl` (`IDSQ`) sequence groups.
- Builds `Skeleton3D`, skinned `ArrayMesh` surfaces, `StandardMaterial3D` materials (with chroma-key blue-fringe cleanup & opaque RGB edge dilation on masked textures), and `MdlBodyGroupController`.
- Imports RLE skeletal animations into `AnimationPlayer` (`AnimationLibrary`) with root motion stripping (`zero_motion_bone_movement`) and sequence `Animation` method events (`_on_mdl_anim_event`).
- Generates `BoneAttachment3D` + `Area3D`/`StaticBody3D` HitBoxes (`BoxShape3D`) and `Marker3D` attachment points.
- Optional **Player `p_weapons`** attachment (off by default): imports selected `p_*.mdl` world weapon models in Half-Life game slot order (`p_crowbar`, `p_9mmhandgun`, `p_357`, `p_9mmAR`, `p_shotgun`, `p_crossbow`, `p_rpg`, `p_gauss`, `p_egon`, `p_hgun`, `p_grenade`, `p_satchel`, `p_tripmine`, `p_squeak`, plus mod weapons), aligning them via GoldSrc `StudioMergeBones` bone matching onto `WeaponAttachment/Weapons` with only the active weapon visible.
- Optional **Viewmodel `v_weapons`** attachment (off by default): imports selected `v_*.mdl` first-person viewmodels under a `ViewModels` node positioned at the player's eye/view origin, posed to their idle frame, with only the first viewmodel visible initially.
- **Player Setup** (**Project > Tools > Half-Life Tools > Player Setup...**): builds `Root > PlayerModel` (`Y = 1` foot alignment) in the active scene from an existing `.tscn` or straight from a `.mdl`, optionally creating a first-person **Camera for `v_weapons`** at eye height (parenting `ViewModels` under it) and attaching **MdlPlayerSkinSwapper** on `Root`.
- **Skin Swapper** (**Project > Tools > Half-Life Tools > Skin Swapper...** + custom inspector): batch-imports Half-Life player skin `.mdl` files as scenes and swaps them on a Player `Root` at runtime or in Edit Mode — meshes/materials are copied by relative path while skinning indices are remapped **by bone name** onto the live `Skeleton3D` (missing extra bones are created on demand), so bones, animations, and mounted `p_weapons` / `ViewModels` never break.
- Native `.mdl` `EditorImportPlugin` for files inside `res://` plus **Project > Tools > Half-Life Tools > MDL Model Importer...**.

### GoldSrc BSP v30 Map Importer
- Parses BSP v30 geometry, embedded & external **WAD3** (`.wad`) textures, and `LUMP_LIGHTING` RGB888 lightmaps packed into padded `ImageTexture` atlases with exact UV2 coordinates and custom `goldsrc_lightmapped.gdshader` / `goldsrc_lightmapped_cutout.gdshader`.
- Chroma-key blue-fringe cleanup & RGB dilation on `{` masked and `rendermode 4` (`kRenderTransAlpha`) textures, plus `rendermode 2` translucent brush alpha.
- **Occlusion Culling & Map Splitting**: splits world solid and water geometry into 3D spatial chunks (`WorldGeometry/Chunk_X_Y_Z`, `Water/Water_X_Y_Z`) with `OccluderInstance3D` (`ArrayOccluder3D`) generated for opaque chunks.
- **6-Sided Skyboxes**: loads `gfx/env/<skyname>{ft,bk,lf,rt,up,dn}.{tga,bmp}` into a `WorldEnvironment` `Sky` shader (`goldsrc_skybox.gdshader`).
- **Light Brushes**: parses `lights.rad`, `<map>.rad`, `info_texlights`, and `~`/`+0~` self-lit brush faces to spawn clustered `OmniLight3D` nodes under `LightBrushes/`.
- **Entities & Colliders**: imports brush and point entities (with optional **Include Bsp Entity script** `BspEntity` metadata toggle, off by default), configurable `func_illusionary` colliders (`Solid`, `Trigger`, `None`), `trigger_*` / `func_ladder` `Area3D` volumes, `clip` / `sky` colliders, `func_train` / `func_tracktrain` origin snapping, and entity `.mdl` prop loading (with animations disabled on map props by default).
- Native `.bsp` `EditorImportPlugin` for files inside `res://` plus **Project > Tools > Half-Life Tools > BSP Map Importer...**.

### Half-Life Tools Settings
- **Project > Tools > Half-Life Tools > Settings (Paths & Defaults)...** stores your Half-Life installation path, active mod folder (with auto-detection), extra WAD folders, and default model/map output folders in `EditorSettings`.
- **Project > Tools > Half-Life Tools > MDL Import Settings...** configures persistent default `.mdl` import options (scale, skin family, bodygroups, animations, root motion, events, texture filter/cutout, hitboxes, attachments, and `Import Player p_weapons` with per-weapon checkboxes) shared by the **MDL Model Importer** dialog and native `res://` `.mdl` imports.
- **Project > Tools > Half-Life Tools > BSP Map Import Settings...** configures persistent default `.bsp` map import options (scale, sky/colliders, `func_illusionary` mode, chunking & occluders, lightmap atlas/overbright/dynamic weight, skybox, light brushes, entities, `Include Bsp Entity script`, and entity `.mdl` props/animations) shared by the **BSP Map Importer** dialog and native `res://` `.bsp` imports.
- Both importer dialogs also include **Save as Default Settings** and quick-jump buttons to their settings tab.

## Native Speedup (GDExtension)

The `.mdl` parser and the skinned mesh builder ship with an optional C++ GDExtension
(`gdextension/halflife_tools.gdextension`) that runs the hot paths natively. Prebuilt
binaries for **Linux x86_64** and **Windows x86_64** (debug + release) are included in
`gdextension/bin/`, so no setup is required.

Measured with the A/B harness on a synthetic GoldSrc-scale model (≈200 KB, 2998
triangles, 90 animation frames, 256×256 texture), comparing against the pure-GDScript
implementations on the same machine:

| Path | GDScript | Native (C++) |
| --- | --- | --- |
| `MdlV10Parser.parse_file` | 24.0 ms | **21.1 ms** |
| `_build_single_model_mesh` | 11.0 ms | **8.8 ms** |

Both implementations are dominated by building the identical `Dictionary`/`Array`
output structures (engine-side Variant costs), so the native module's overall win is
the removal of the GDScript interpreter overhead on top (~10–30%); the numeric
sub-loops (palette expansion, RLE animation decompression, per-vertex transforms) are
considerably faster natively. Results are held to deep equality by an A/B test, so the
two paths cannot drift apart.

- The addon detects the native `HLToolsNative` class at runtime and uses it automatically.
- If a platform binary is missing or fails to load, the wrappers fall back to the original
  pure-GDScript implementations with identical results — imports can never break because
  of the native module.
- The BSP parser and all editor dialogs remain pure GDScript.
- To debug against GDScript only, set `MdlV10Parser._force_gdscript = true` and/or
  `MdlPlayerModelBuilder._force_gdscript_mesh = true`.

To rebuild or modify the native module, see [`native/README.md`](native/README.md).

## Installation (Godot 4.2+)

1. Copy `Godot/addons/halflife_tools` into your Godot project at `res://addons/halflife_tools`.
2. Open **Project > Project Settings > Plugins** and enable **Half-Life Tools**.
3. Open **Project > Tools > Half-Life Tools > Settings...** and point **Half-Life Folder** to your Half-Life directory (e.g. `.../Steam/steamapps/common/Half-Life`).
4. Enable **Rendering > Occlusion Culling > Use Occlusion Culling** in **Project Settings** (enabled by default in Godot 4) to take advantage of generated `OccluderInstance3D` world chunks.
