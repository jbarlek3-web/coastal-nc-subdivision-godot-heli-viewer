extends Node3D
## Builds the raised 3D terrain slab + toggleable parcel layers from
## res://data/scene_clean.json (strict-allowlist sanitized, local meters).
## Coordinate mapping (Y-up): GIS X -> +X (East), GIS Y -> -Z (North),
## elevation -> +Y via (z - z_min) * VE.

var data: Dictionary = {}
var ve: float = 2.0
var z_min: float = 0.0
var extent: Dictionary = {}
var dem_extent: Dictionary = {}
var grid: Array = []
var span: float = 1000.0
var layers: Dictionary = {}
var subject_fill_mat: StandardMaterial3D
var helipad: Node3D
var helipad_ring_mat: StandardMaterial3D
var landing_gis := Vector2.ZERO
var parcel_center := Vector3.ZERO

func load_data() -> bool:
	var f := FileAccess.open("res://data/scene_clean.json", FileAccess.READ)
	if f == null:
		push_error("scene_clean.json missing")
		return false
	var parsed = JSON.parse_string(f.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("scene_clean.json parse failed")
		return false
	data = parsed
	ve = float(data.get("ve", 2.0))
	z_min = float(data.get("z_min", 0.0))
	extent = data["extent"]
	dem_extent = data["dem_extent"]
	grid = data["dem_grid"]
	span = maxf(float(extent["east"]) - float(extent["west"]),
		float(extent["north"]) - float(extent["south"]))
	var lp: Array = data["landing"]
	landing_gis = Vector2(float(lp[0]), float(lp[1]))
	return true

## Bilinear DEM height sampler. Input GIS meters (x east, y north),
## returns world Y. Shared by draped layers, landing and Walk Mode.
func sample_y(x: float, y: float) -> float:
	var rows := grid.size()
	var cols: int = (grid[0] as Array).size()
	var fx := clampf((x - float(dem_extent["west"])) /
		(float(dem_extent["east"]) - float(dem_extent["west"])) * float(cols - 1), 0.0, float(cols - 1))
	# grid row 0 is the northern edge
	var fy := clampf((float(dem_extent["north"]) - y) /
		(float(dem_extent["north"]) - float(dem_extent["south"])) * float(rows - 1), 0.0, float(rows - 1))
	var x0 := int(floor(fx)); var y0 := int(floor(fy))
	var x1 := mini(x0 + 1, cols - 1); var y1 := mini(y0 + 1, rows - 1)
	var tx := fx - float(x0); var ty := fy - float(y0)
	var a := float(grid[y0][x0]); var b := float(grid[y0][x1])
	var c := float(grid[y1][x0]); var d := float(grid[y1][x1])
	var z := lerpf(lerpf(a, b, tx), lerpf(c, d, tx), ty)
	return (z - z_min) * ve

func to_world(x: float, y: float, lift: float = 0.0) -> Vector3:
	return Vector3(x, sample_y(x, y) + lift, -y)

func landing_world() -> Vector3:
	return to_world(landing_gis.x, landing_gis.y)

func _mat(color: Color, unshaded: bool = false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	if color.a < 0.999:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if unshaded:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

func _mesh_instance(verts: PackedVector3Array, mat: Material,
		uvs: PackedVector2Array = PackedVector2Array(),
		normals: PackedVector3Array = PackedVector3Array()) -> MeshInstance3D:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	if uvs.size() == verts.size():
		arrays[Mesh.ARRAY_TEX_UV] = uvs
	if normals.size() == verts.size():
		arrays[Mesh.ARRAY_NORMAL] = normals
	else:
		var n := PackedVector3Array()
		n.resize(verts.size())
		for i in range(0, verts.size() - 2, 3):
			var fn := (verts[i + 1] - verts[i]).cross(verts[i + 2] - verts[i])
			fn = fn.normalized() if fn.length() > 0.0001 else Vector3.UP
			n[i] = fn; n[i + 1] = fn; n[i + 2] = fn
		arrays[Mesh.ARRAY_NORMAL] = n
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	return mi

func build_all() -> void:
	_build_terrain_slab()
	_build_contours()
	_build_parcels()
	_build_roads()
	_build_water()
	_build_massing()
	_build_helipad()
	_build_north_arrow()

func _layer(name: String) -> Node3D:
	var n := Node3D.new()
	n.name = name
	add_child(n)
	layers[name] = n
	return n

func set_layer_visible(name: String, vis: bool) -> void:
	if layers.has(name):
		(layers[name] as Node3D).visible = vis

func _build_terrain_slab() -> void:
	var layer := _layer("terrain")
	var w := float(extent["east"]) - float(extent["west"])
	var d := float(extent["north"]) - float(extent["south"])
	var nx := 140
	var nz := 140
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var heights: Array = []
	for j in range(nz + 1):
		var row: Array = []
		for i in range(nx + 1):
			var x := float(extent["west"]) + w * float(i) / float(nx)
			var y := float(extent["north"]) - d * float(j) / float(nz)
			row.append(to_world(x, y))
		heights.append(row)
	for j in range(nz):
		for i in range(nx):
			var a: Vector3 = heights[j][i]; var b: Vector3 = heights[j][i + 1]
			var c: Vector3 = heights[j + 1][i]; var e: Vector3 = heights[j + 1][i + 1]
			var ua := Vector2(float(i) / nx, float(j) / nz)
			var ub := Vector2(float(i + 1) / nx, float(j) / nz)
			var uc := Vector2(float(i) / nx, float(j + 1) / nz)
			var ue := Vector2(float(i + 1) / nx, float(j + 1) / nz)
			verts.append_array([a, b, c, b, e, c])
			uvs.append_array([ua, ub, uc, ub, ue, uc])
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = load("res://data/ortho.jpg")
	mat.roughness = 1.0
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	layer.add_child(_mesh_instance(verts, mat, uvs))
	# Skirt walls + bottom cap (dark slate) -> raised slab over #0b1220
	var bottom := -span * 0.085
	var skirt := PackedVector3Array()
	var perim: Array = []
	for i in range(nx + 1): perim.append(heights[0][i])
	for j in range(1, nz + 1): perim.append(heights[j][nx])
	for i in range(nx - 1, -1, -1): perim.append(heights[nz][i])
	for j in range(nz - 1, 0, -1): perim.append(heights[j][0])
	for i in range(perim.size()):
		var a: Vector3 = perim[i]
		var b: Vector3 = perim[(i + 1) % perim.size()]
		var a2 := Vector3(a.x, bottom, a.z)
		var b2 := Vector3(b.x, bottom, b.z)
		skirt.append_array([a, b, a2, b, b2, a2])
	var x0 := float(extent["west"]); var x1 := float(extent["east"])
	var z0 := -float(extent["north"]); var z1 := -float(extent["south"])
	skirt.append_array([
		Vector3(x0, bottom, z0), Vector3(x1, bottom, z0), Vector3(x0, bottom, z1),
		Vector3(x1, bottom, z0), Vector3(x1, bottom, z1), Vector3(x0, bottom, z1)])
	layer.add_child(_mesh_instance(skirt, _mat(Color(0.11, 0.14, 0.20))))

func _ribbon(pts: Array, width: float, mat: Material, lift: float, closed: bool = false) -> MeshInstance3D:
	return _mesh_instance(_ribbon_verts(pts, width, lift, closed), mat)

func _ribbon_verts(pts: Array, width: float, lift: float, closed: bool = false) -> PackedVector3Array:
	# Horizontal ribbon draped on terrain. pts are Vector2 GIS meters.
	var verts := PackedVector3Array()
	var n := pts.size()
	var count := n if closed else n - 1
	for i in range(count):
		var p: Vector2 = pts[i]
		var q: Vector2 = pts[(i + 1) % n]
		var dir := (q - p)
		if dir.length() < 0.001:
			continue
		dir = dir.normalized()
		var side := Vector2(-dir.y, dir.x) * width * 0.5
		# subdivide long segments so ribbon hugs terrain
		var steps := maxi(1, int(p.distance_to(q) / 18.0))
		for s in range(steps):
			var a := p.lerp(q, float(s) / steps)
			var b := p.lerp(q, float(s + 1) / steps)
			var a1 := to_world(a.x + side.x, a.y + side.y, lift)
			var a2 := to_world(a.x - side.x, a.y - side.y, lift)
			var b1 := to_world(b.x + side.x, b.y + side.y, lift)
			var b2 := to_world(b.x - side.x, b.y - side.y, lift)
			verts.append_array([a1, a2, b1, b1, a2, b2])
	return verts

func _fill_polygon(ring: Array, mat: Material, lift: float) -> MeshInstance3D:
	var poly := PackedVector2Array()
	for p in ring:
		poly.append(Vector2(float(p[0]), float(p[1])))
	if poly.size() > 1 and poly[0].distance_to(poly[poly.size() - 1]) < 0.01:
		poly.remove_at(poly.size() - 1)
	var idx := Geometry2D.triangulate_polygon(poly)
	var verts := PackedVector3Array()
	for t in range(0, idx.size() - 2, 3):
		_subdivide(poly[idx[t]], poly[idx[t + 1]], poly[idx[t + 2]], 4, lift, verts)
	return _mesh_instance(verts, mat)

func _subdivide(a: Vector2, b: Vector2, c: Vector2, depth: int, lift: float,
		verts: PackedVector3Array) -> void:
	if depth <= 0 or a.distance_to(b) < 14.0:
		verts.append_array([to_world(a.x, a.y, lift), to_world(b.x, b.y, lift),
			to_world(c.x, c.y, lift)])
		return
	var ab := (a + b) * 0.5; var bc := (b + c) * 0.5; var ca := (c + a) * 0.5
	_subdivide(a, ab, ca, depth - 1, lift, verts)
	_subdivide(ab, b, bc, depth - 1, lift, verts)
	_subdivide(ca, bc, c, depth - 1, lift, verts)
	_subdivide(ab, bc, ca, depth - 1, lift, verts)

func _ring_pts(ring: Array) -> Array:
	var pts: Array = []
	for p in ring:
		pts.append(Vector2(float(p[0]), float(p[1])))
	return pts

func _build_contours() -> void:
	var layer := _layer("contours")
	var rows := grid.size()
	var cols: int = (grid[0] as Array).size()
	var zmax := float(data.get("z_max", z_min))
	var step := maxf(2.0, roundf((zmax - z_min) / 14.0))
	var mat := _mat(Color(1, 1, 1, 0.16), true)
	var all_verts := PackedVector3Array()
	var lev := ceilf(z_min / step) * step
	while lev < zmax:
		for j in range(rows - 1):
			for i in range(cols - 1):
				var gx := func(ii: int) -> float:
					return float(dem_extent["west"]) + (float(dem_extent["east"]) -
						float(dem_extent["west"])) * float(ii) / float(cols - 1)
				var gy := func(jj: int) -> float:
					return float(dem_extent["north"]) - (float(dem_extent["north"]) -
						float(dem_extent["south"])) * float(jj) / float(rows - 1)
				var corners := [
					[Vector2(gx.call(i), gy.call(j)), float(grid[j][i])],
					[Vector2(gx.call(i + 1), gy.call(j)), float(grid[j][i + 1])],
					[Vector2(gx.call(i + 1), gy.call(j + 1)), float(grid[j + 1][i + 1])],
					[Vector2(gx.call(i), gy.call(j + 1)), float(grid[j + 1][i])]]
				var cr: Array = []
				for e in range(4):
					var p: Array = corners[e]
					var q: Array = corners[(e + 1) % 4]
					if (p[1] - lev) * (q[1] - lev) < 0.0:
						var t: float = (lev - float(p[1])) / (float(q[1]) - float(p[1]))
						cr.append((p[0] as Vector2).lerp(q[0], t))
				if cr.size() >= 2:
					all_verts.append_array(_ribbon_verts([cr[0], cr[1]], 0.8, 0.55))
		lev += step
	layer.add_child(_mesh_instance(all_verts, mat))

func _build_parcels() -> void:
	var layer := _layer("parcels")
	var ring: Array = data["subject_ring"]
	var pts := _ring_pts(ring)
	var cx := 0.0; var cy := 0.0
	for p in pts:
		cx += p.x; cy += p.y
	parcel_center = to_world(cx / pts.size(), cy / pts.size())
	var landlocked := (data["frontage_edges"] as Array).is_empty()
	var accent := Color(1.0, 0.37, 0.48) if landlocked else Color(0.18, 0.90, 0.66)
	subject_fill_mat = _mat(Color(accent.r, accent.g, accent.b, 0.30), true)
	layer.add_child(_fill_polygon(ring, subject_fill_mat, 1.0))
	layer.add_child(_ribbon(pts, 3.2, _mat(accent, true), 1.7, true))
	var nmat := _mat(Color(0.81, 0.85, 0.90, 0.35), true)
	for nb in data.get("neighbors", []):
		layer.add_child(_ribbon(_ring_pts(nb), 1.6, nmat, 0.8, true))

func _build_roads() -> void:
	var layer := _layer("roads")
	var rmat := _mat(Color(0.95, 0.96, 0.98, 0.88), true)
	var road_verts := PackedVector3Array()
	for rd in data.get("roads", []):
		road_verts.append_array(_ribbon_verts(_ring_pts(rd), 5.5, 1.1))
	layer.add_child(_mesh_instance(road_verts, rmat))
	var amat := _mat(Color(0.96, 0.75, 0.31), true)
	for e in data.get("frontage_edges", []):
		layer.add_child(_ribbon(_ring_pts(e), 7.5, amat, 2.1))

func _build_water() -> void:
	var layer := _layer("water")
	for w in data.get("wetlands", []):
		var ring: Array = w["ring"]
		layer.add_child(_fill_polygon(ring, _mat(Color(0.13, 0.78, 0.85, 0.42), true), 1.15))
		layer.add_child(_ribbon(_ring_pts(ring), 2.2, _mat(Color(0.21, 0.88, 0.94, 0.9), true), 1.5, true))

func _build_massing() -> void:
	var layer := _layer("massing")
	var wall := _mat(Color(0.85, 0.77, 0.60))
	var roof_mat := _mat(Color(0.54, 0.35, 0.27))
	var win_mat := _mat(Color(1.0, 0.85, 0.45), true)
	var door_mat := _mat(Color(0.16, 0.12, 0.10))
	for b in data.get("massing", []):
		var c: Array = b["center"]
		var base := to_world(float(c[0]), float(c[1]))
		var w := float(b["w"]); var d := float(b["d"]); var h := float(b["h"])
		var box := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(w, h, d)
		box.mesh = bm
		box.material_override = wall
		box.position = base + Vector3(0, h * 0.5, 0)
		layer.add_child(box)
		var roof := MeshInstance3D.new()
		var pm := PrismMesh.new()
		pm.size = Vector3(w * 1.08, h * 0.45, d * 1.08)
		pm.left_to_right = 0.5
		roof.mesh = pm
		roof.material_override = roof_mat
		roof.position = base + Vector3(0, h + h * 0.225, 0)
		layer.add_child(roof)
		# windows + entry on the south face
		for k in range(3):
			var win := MeshInstance3D.new()
			var wm := BoxMesh.new()
			wm.size = Vector3(w * 0.14, h * 0.28, 0.18)
			win.mesh = wm
			win.material_override = win_mat
			win.position = base + Vector3(-w * 0.3 + w * 0.3 * k, h * 0.58, d * 0.5 + 0.1)
			layer.add_child(win)
		var door := MeshInstance3D.new()
		var dm := BoxMesh.new()
		dm.size = Vector3(w * 0.16, h * 0.52, 0.2)
		door.mesh = dm
		door.material_override = door_mat
		door.position = base + Vector3(0, h * 0.26, d * 0.5 + 0.1)
		layer.add_child(door)

func _build_helipad() -> void:
	helipad = Node3D.new()
	helipad.name = "Helipad"
	add_child(helipad)
	var base := landing_world()
	helipad.position = base + Vector3(0, 0.35, 0)
	var disc := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 15.0; cm.bottom_radius = 15.0; cm.height = 0.5
	cm.radial_segments = 40
	disc.mesh = cm
	disc.material_override = _mat(Color(0.08, 0.10, 0.14, 0.82), true)
	helipad.add_child(disc)
	helipad_ring_mat = _mat(Color(0.96, 0.75, 0.31), true)
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 13.4; tm.outer_radius = 15.0
	tm.rings = 40; tm.ring_segments = 8
	ring.mesh = tm
	ring.material_override = helipad_ring_mat
	ring.position.y = 0.3
	helipad.add_child(ring)
	# Amber "H"
	for spec in [[-4.2, 0.0, 1.7, 9.0], [4.2, 0.0, 1.7, 9.0], [0.0, 0.0, 7.0, 1.7]]:
		var bar := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(spec[2], 0.45, spec[3])
		bar.mesh = bm
		bar.material_override = helipad_ring_mat
		bar.position = Vector3(spec[0], 0.35, spec[1])
		helipad.add_child(bar)

func _build_north_arrow() -> void:
	var g := Node3D.new()
	add_child(g)
	var x := float(extent["east"]) - span * 0.07
	var y := float(extent["north"]) - span * 0.07
	g.position = to_world(x, y, span * 0.035)
	var cone := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.0; cm.bottom_radius = span * 0.016; cm.height = span * 0.06
	cm.radial_segments = 4
	cone.mesh = cm
	cone.material_override = _mat(Color.WHITE, true)
	cone.rotation_degrees = Vector3(-90, 45, 0)
	g.add_child(cone)
	var lab := Label3D.new()
	lab.text = "N"
	lab.font_size = 128
	lab.pixel_size = span * 0.00045
	lab.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lab.modulate = Color.WHITE
	lab.position = Vector3(0, span * 0.02, span * 0.045)
	g.add_child(lab)
