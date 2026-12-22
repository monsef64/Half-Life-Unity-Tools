@tool
class_name GoldSrcCoordinates
extends RefCounted

## Converts GoldSrc (Right-Handed, +X forward, +Y left, +Z up, inches)
## to Godot 4 (Right-Handed, +X right, +Y up, -Z forward, meters).
## Note: This axis permutation has determinant +1 (a proper rotation).

const DEFAULT_SCALE := 0.0254

# GoldSrc player standing eye height above origin (units, +Z up in GoldSrc).
const PLAYER_STANDING_VIEW_OFFSET_UNITS := 28.0
# Extra vertical offset applied to the eye position for first-person viewmodels.
const PLAYER_VIEWMODEL_VERTICAL_OFFSET_UNITS := -1.0


## Local-space eye position of a standing player (Godot Y-up), used for the
## first-person v_weapons camera in Player Setup.
static func get_player_eye_local_position(scale: float = DEFAULT_SCALE) -> Vector3:
	var s := scale if scale > 0.0 else DEFAULT_SCALE
	return Vector3(0.0, PLAYER_STANDING_VIEW_OFFSET_UNITS * s, 0.0)


## Local-space position for first-person viewmodels (eye height + viewmodel offset).
static func get_viewmodel_local_position(scale: float = DEFAULT_SCALE) -> Vector3:
	var s := scale if scale > 0.0 else DEFAULT_SCALE
	return Vector3(0.0, (PLAYER_STANDING_VIEW_OFFSET_UNITS + PLAYER_VIEWMODEL_VERTICAL_OFFSET_UNITS) * s, 0.0)


static func pos_to_godot(gx: float, gy: float, gz: float, scale: float = DEFAULT_SCALE) -> Vector3:
	return Vector3(-gy * scale, gz * scale, -gx * scale)


static func vec_to_godot(gs: Vector3, scale: float = DEFAULT_SCALE) -> Vector3:
	return Vector3(-gs.y * scale, gs.z * scale, -gs.x * scale)


static func dir_to_godot(gx: float, gy: float, gz: float) -> Vector3:
	return Vector3(-gy, gz, -gx)


static func vec_dir_to_godot(gs: Vector3) -> Vector3:
	return Vector3(-gs.y, gs.z, -gs.x)


## Converts GoldSrc bone Euler angles (radians, ZYX intrinsic / XYZ extrinsic)
## matching Valve's AngleQuaternion, mapped into Godot's Right-Handed basis.
static func rot_to_godot(rx: float, ry: float, rz: float) -> Quaternion:
	var hp := rx * 0.5
	var hy := ry * 0.5
	var hr := rz * 0.5

	var sp := sin(hp)
	var cp := cos(hp)
	var sy := sin(hy)
	var cy := cos(hy)
	var sr := sin(hr)
	var cr := cos(hr)

	var gx := sp * cy * cr - cp * sy * sr
	var gy := cp * sy * cr + sp * cy * sr
	var gz := cp * cy * sr - sp * sy * cr
	var gw := cp * cy * cr + sp * sy * sr

	return Quaternion(-gy, gz, -gx, gw).normalized()


## Converts GoldSrc entity "angles" (pitch, yaw, roll in degrees) or "angle"
## into a Godot Basis (Right-Handed: +X right, +Y up, -Z forward).
static func entity_angles_to_basis(pitch_deg: float, yaw_deg: float, roll_deg: float) -> Basis:
	# GoldSrc pitch = +Y (tilts nose down when positive -> -X in Godot),
	# yaw = +Z (turns left when positive -> +Y in Godot),
	# roll = +X (tilts right down when positive -> -Z in Godot).
	var b := Basis()
	b = b.rotated(Vector3.BACK, deg_to_rad(-roll_deg))
	b = b.rotated(Vector3.RIGHT, deg_to_rad(-pitch_deg))
	b = b.rotated(Vector3.UP, deg_to_rad(yaw_deg))
	return b
