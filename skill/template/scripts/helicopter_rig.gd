extends Node3D
## Minimal cockpit rig attached to the camera: dark canopy struts,
## spinning translucent overhead rotor, landing skid tips, hover bob.
## Fades out near touchdown via set_fade().

var rotor: Node3D
var mats: Array = []
var fade: float = 1.0
var bank: float = 0.0  # roll into turns, set by controller
var time: float = 0.0
var strut_l: MeshInstance3D
var strut_r: MeshInstance3D
var skid_l: MeshInstance3D
var skid_r: MeshInstance3D
var dash: MeshInstance3D

func _mat(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.no_depth_test = true
	mats.append([m, color.a])
	return m

func _box(size: Vector3, pos: Vector3, mat: Material, rot_z: float = 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.rotation.z = rot_z
	add_child(mi)
	return mi

func _ready() -> void:
	var dark := _mat(Color(0.05, 0.07, 0.10, 0.92))
	var rotor_mat := _mat(Color(0.75, 0.82, 0.92, 0.45))
	var accent := _mat(Color(0.96, 0.75, 0.31, 0.95))
	# Canopy struts (repositioned per-frame for aspect)
	strut_l = _box(Vector3(0.055, 2.6, 0.055), Vector3(-1.5, 0, -2.0), dark, 0.22)
	strut_r = _box(Vector3(0.055, 2.6, 0.055), Vector3(1.5, 0, -2.0), dark, -0.22)
	# Dashboard sill across the bottom
	dash = _box(Vector3(4.2, 0.34, 0.1), Vector3(0, -1.05, -2.0), dark)
	# Landing skid tips peeking at lower corners
	skid_l = _box(Vector3(0.07, 0.07, 1.5), Vector3(-1.35, -1.15, -1.7), dark)
	skid_r = _box(Vector3(0.07, 0.07, 1.5), Vector3(1.35, -1.15, -1.7), dark)
	_box(Vector3(0.05, 0.55, 0.05), Vector3(-1.35, -0.9, -2.2), dark, 0.35)
	_box(Vector3(0.05, 0.55, 0.05), Vector3(1.35, -0.9, -2.2), dark, -0.35)
	# Overhead rotor: mast + two translucent blade pairs, spinning
	_box(Vector3(0.06, 0.5, 0.06), Vector3(0, 1.45, -0.4), dark)
	rotor = Node3D.new()
	rotor.position = Vector3(0, 1.68, -0.4)
	add_child(rotor)
	for ang in [0.0, PI * 0.5]:
		var blade := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(7.5, 0.015, 0.5)
		blade.mesh = bm
		blade.material_override = rotor_mat
		blade.rotation.y = ang
		rotor.add_child(blade)
	var disc := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 3.75; cm.bottom_radius = 3.75; cm.height = 0.012
	cm.radial_segments = 48
	disc.mesh = cm
	disc.material_override = _mat(Color(0.75, 0.82, 0.92, 0.10))
	rotor.add_child(disc)

func set_fade(f: float) -> void:
	fade = clampf(f, 0.0, 1.0)
	visible = fade > 0.02
	for pair in mats:
		var m: StandardMaterial3D = pair[0]
		var c := m.albedo_color
		c.a = float(pair[1]) * fade
		m.albedo_color = c

func _process(delta: float) -> void:
	if not visible:
		return
	time += delta
	rotor.rotation.y += delta * 22.0
	# Gentle hover bob
	position.y = sin(time * 1.7) * 0.035
	rotation.z = bank + sin(time * 0.9) * 0.006
	# Keep struts/skids at frame edges on any aspect (portrait phones too)
	var vp := get_viewport().get_visible_rect().size
	var aspect := vp.x / maxf(vp.y, 1.0)
	var half_h := tan(deg_to_rad(50.0) * 0.5) * 2.0
	var half_w := half_h * aspect
	strut_l.position.x = -half_w * 0.94
	strut_r.position.x = half_w * 0.94
	skid_l.position.x = -half_w * 0.82
	skid_r.position.x = half_w * 0.82
	dash.position.y = -half_h * 1.02
	skid_l.position.y = -half_h * 0.92
	skid_r.position.y = -half_h * 0.92
