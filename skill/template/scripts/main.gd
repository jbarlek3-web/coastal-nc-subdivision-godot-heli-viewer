extends Node3D
## Helicopter Parcel Viewer Skill controller.
## Modes: HELICOPTER -> FLYING_IN -> WALK -> TAKING_OFF -> HELICOPTER

enum Mode { HELICOPTER, FLYING_IN, WALK, TAKING_OFF }

const EYE := 1.72

var builder: Node3D
var cam: Camera3D
var rig: Node3D
var mode: int = Mode.HELICOPTER
var span: float = 1000.0

# Helicopter orbit state
var target := Vector3.ZERO
var yaw := 0.65
var elev := 0.62
var dist := 900.0
var home_yaw := 0.65
var home_elev := 0.62
var home_dist := 900.0
var home_target := Vector3.ZERO

# Walk state
var heli_heading := 0.65  # nose heading; turns toward travel direction
var heli_bank := 0.0
var walk_yaw := 0.0
var walk_pitch := -0.06
var dpad := Vector2.ZERO

# Transition state
var trans_t := 0.0
var trans_dur := 6.0
var trans_from := Vector3.ZERO
var trans_ctrl := Vector3.ZERO
var trans_to := Vector3.ZERO
var look_from := Vector3.ZERO
var look_to := Vector3.ZERO

var dragging := false
var touches: Dictionary = {}
var pinch_dist := 0.0
var velocity := Vector3.ZERO
var prev_cam_pos := Vector3.ZERO
var elapsed := 0.0
var js_timer := 0.0
var last_msec := 0

# HUD
var cta: Button
var telemetry: Label
var title_label: Label
var site_panel: PanelContainer
var layers_panel: PanelContainer
var dpad_box: GridContainer
var heli_controls: HBoxContainer
var hint_label: Label
var layer_checks: Dictionary = {}
var toggles_box: HBoxContainer

const LAYER_DEFS := [
	["contours", "DEM Contours"],
	["parcels", "Subject Parcel & Neighbors"],
	["roads", "Roads & Frontage"],
	["water", "Water & Flood"],
	["massing", "Conceptual Structure / Massing"],
	["helicopter", "Helicopter Frame"],
]

func _ready() -> void:
	builder = $SceneBuilder
	cam = $Camera3D
	if not builder.load_data():
		return
	builder.build_all()
	span = builder.span
	rig = Node3D.new()
	rig.set_script(load("res://scripts/helicopter_rig.gd"))
	cam.add_child(rig)
	target = builder.parcel_center
	home_target = target
	dist = span * 0.92
	home_dist = dist
	home_yaw = yaw
	home_elev = elev
	_build_hud()
	_apply_heli_camera(0.0)
	prev_cam_pos = cam.global_position
	get_viewport().size_changed.connect(_layout_hud)
	_layout_hud()
	_publish_state()

# ---------------------------------------------------------------- camera math
func _orbit_pos() -> Vector3:
	return target + Vector3(sin(yaw) * cos(elev), sin(elev), cos(yaw) * cos(elev)) * dist

func _apply_heli_camera(delta: float) -> void:
	var bob := sin(elapsed * 1.7) * span * 0.004
	cam.global_position = _orbit_pos() + Vector3(0, bob, 0)
	cam.look_at(target, Vector3.UP)
	if delta > 0.0:
		velocity = velocity.lerp((cam.global_position - prev_cam_pos) / delta, 0.25)

func _walk_forward() -> Vector3:
	return Vector3(-sin(walk_yaw), 0, -cos(walk_yaw))

func _apply_walk_camera() -> void:
	var p := cam.global_position
	var gx := clampf(p.x, float(builder.extent["west"]) + 4.0, float(builder.extent["east"]) - 4.0)
	var gy := clampf(-p.z, float(builder.extent["south"]) + 4.0, float(builder.extent["north"]) - 4.0)
	p.x = gx
	p.z = -gy
	p.y = builder.sample_y(gx, gy) + EYE * builder.ve
	cam.global_position = p
	cam.rotation = Vector3(walk_pitch, walk_yaw, 0)

func _ease(t: float) -> float:
	return t * t * (3.0 - 2.0 * t)

func _bezier(a: Vector3, b: Vector3, c: Vector3, t: float) -> Vector3:
	return a.lerp(b, t).lerp(b.lerp(c, t), t)

# ---------------------------------------------------------------- transitions
func start_fly_in() -> void:
	if mode != Mode.HELICOPTER:
		return
	mode = Mode.FLYING_IN
	trans_t = 0.0
	trans_dur = 6.0
	trans_from = cam.global_position
	var land: Vector3 = builder.landing_world()
	trans_to = land + Vector3(0, EYE * builder.ve, 0)
	trans_ctrl = trans_from.lerp(trans_to, 0.45) + Vector3(0, span * 0.16, 0)
	look_from = target
	var facing: Vector3 = builder.parcel_center - land
	facing.y = 0
	facing = facing.normalized() if facing.length() > 1.0 else Vector3(0, 0, -1)
	look_to = trans_to + facing * 60.0 + Vector3(0, -4.0, 0)
	walk_yaw = atan2(-facing.x, -facing.z)
	walk_pitch = -0.06
	cta.text = "Landing..."
	cta.disabled = true
	_publish_state()

func start_take_off() -> void:
	if mode != Mode.WALK:
		return
	mode = Mode.TAKING_OFF
	trans_t = 0.0
	trans_dur = 5.0
	trans_from = cam.global_position
	target = home_target
	yaw = home_yaw
	elev = home_elev
	dist = home_dist
	trans_to = _orbit_pos()
	trans_ctrl = trans_from.lerp(trans_to, 0.4) + Vector3(0, span * 0.22, 0)
	look_from = trans_from + _walk_forward() * 60.0
	look_to = target
	cta.text = "Taking off..."
	cta.disabled = true
	_publish_state()

func _finish_transition() -> void:
	if mode == Mode.FLYING_IN:
		mode = Mode.WALK
		cam.global_position = trans_to
		_apply_walk_camera()
		rig.set_fade(0.0)
		_set_fill_alpha(0.07)
		cta.text = "Take Off (Helicopter)"
		cta.disabled = false
		hint_label.text = "Walk: WASD / arrows / D-pad · drag to look · Shift = sprint (2.5x)"
	elif mode == Mode.TAKING_OFF:
		mode = Mode.HELICOPTER
		rig.set_fade(1.0)
		_set_fill_alpha(0.30)
		cta.text = "Fly-in and Land"
		cta.disabled = false
		hint_label.text = "Drag to orbit · scroll/pinch to zoom · WASD to fly"
	dpad_box.visible = mode == Mode.WALK or mode == Mode.HELICOPTER
	heli_controls.visible = mode == Mode.HELICOPTER
	_publish_state()

func _set_fill_alpha(a: float) -> void:
	if builder.subject_fill_mat:
		var c: Color = builder.subject_fill_mat.albedo_color
		c.a = a
		builder.subject_fill_mat.albedo_color = c

# ---------------------------------------------------------------- input
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			dragging = mb.pressed
		elif mb.pressed and mode == Mode.HELICOPTER:
			if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
				dist = clampf(dist * 0.9, span * 0.12, span * 2.4)
			elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				dist = clampf(dist * 1.1, span * 0.12, span * 2.4)
	elif event is InputEventMouseMotion and dragging:
		_drag((event as InputEventMouseMotion).relative)
	elif event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			touches[st.index] = st.position
		else:
			touches.erase(st.index)
			pinch_dist = 0.0
	elif event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		touches[sd.index] = sd.position
		if touches.size() == 2 and mode == Mode.HELICOPTER:
			var pts := touches.values()
			var d: float = (pts[0] as Vector2).distance_to(pts[1])
			if pinch_dist > 0.0 and d > 0.0:
				dist = clampf(dist * pinch_dist / d, span * 0.12, span * 2.4)
			pinch_dist = d
		elif touches.size() <= 1:
			_drag(sd.relative)

func _drag(rel: Vector2) -> void:
	if mode == Mode.HELICOPTER:
		yaw -= rel.x * 0.005
		heli_heading = yaw
		elev = clampf(elev + rel.y * 0.004, 0.12, 1.35)
	elif mode == Mode.WALK:
		walk_yaw -= rel.x * 0.0045
		walk_pitch = clampf(walk_pitch - rel.y * 0.0045, -1.2, 1.2)

func _key_axis() -> Vector2:
	var a := Vector2.ZERO
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT): a.x -= 1
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT): a.x += 1
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP): a.y += 1
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN): a.y -= 1
	return a

# ---------------------------------------------------------------- main loop
func _process(delta: float) -> void:
	# Real elapsed time (delta is capped on slow renderers, which would
	# otherwise slow transitions/walking to a crawl)
	var now := Time.get_ticks_msec()
	var real_delta := delta
	if last_msec > 0:
		real_delta = clampf(float(now - last_msec) / 1000.0, 0.0, 0.5)
	last_msec = now
	elapsed += real_delta
	prev_cam_pos = cam.global_position
	# Pulsing helipad beacon
	if builder.helipad:
		var s := 1.0 + sin(elapsed * 3.2) * 0.05
		builder.helipad.scale = Vector3(s, 1, s)
		builder.helipad.visible = mode != Mode.WALK
	match mode:
		Mode.HELICOPTER:
			var axis := _key_axis() + dpad
			if axis.length() > 1.0:
				axis = axis.normalized()
			if axis != Vector2.ZERO:
				var fwd := Vector3(-sin(yaw), 0, -cos(yaw))
				var right := Vector3(cos(yaw), 0, -sin(yaw))
				var move := (fwd * axis.y + right * axis.x)
				if move.length() > 0.01:
					# Nose into travel: yaw smoothly toward movement heading,
					# banking into the turn (rate-limited, ~70 deg/s).
					var desired := atan2(-move.x, -move.z)
					var turn := clampf(angle_difference(heli_heading, desired),
						-1.2 * real_delta, 1.2 * real_delta)
					heli_heading = wrapf(heli_heading + turn, -PI, PI)
					yaw = heli_heading
					var bank_target := clampf(
						angle_difference(heli_heading, desired) * 0.6, -0.45, 0.45)
					heli_bank = lerpf(heli_bank, bank_target, clampf(real_delta * 4.0, 0.0, 1.0))
					target += move.normalized() * span * 0.28 * real_delta
					target.x = clampf(target.x, float(builder.extent["west"]), float(builder.extent["east"]))
					target.z = clampf(target.z, -float(builder.extent["north"]), -float(builder.extent["south"]))
					target.y = builder.sample_y(target.x, -target.z)
			if axis == Vector2.ZERO:
				heli_bank = lerpf(heli_bank, 0.0, clampf(real_delta * 3.0, 0.0, 1.0))
			rig.bank = heli_bank
			_apply_heli_camera(0.0)
		Mode.FLYING_IN, Mode.TAKING_OFF:
			trans_t += real_delta / trans_dur
			var t := clampf(trans_t, 0.0, 1.0)
			var e := _ease(t)
			cam.global_position = _bezier(trans_from, trans_ctrl, trans_to, e)
			var look := look_from.lerp(look_to, e)
			if cam.global_position.distance_to(look) > 0.5:
				cam.look_at(look, Vector3.UP)
			if mode == Mode.FLYING_IN:
				rig.set_fade(clampf(1.0 - (t - 0.72) / 0.28, 0.0, 1.0))
				_set_fill_alpha(lerpf(0.30, 0.07, e))
			else:
				rig.set_fade(clampf(t / 0.3, 0.0, 1.0))
				_set_fill_alpha(lerpf(0.07, 0.30, e))
			if delta > 0.0:
				velocity = velocity.lerp((cam.global_position - prev_cam_pos) / maxf(real_delta, 0.001), 0.25)
			if trans_t >= 1.0:
				_finish_transition()
		Mode.WALK:
			var axis := _key_axis() + dpad
			if axis.length() > 1.0:
				axis = axis.normalized()
			if axis != Vector2.ZERO:
				var speed := 85.0 if Input.is_key_pressed(KEY_SHIFT) else 34.0  # Shift = 2.5x sprint
				var fwd := _walk_forward()
				var right := Vector3(cos(walk_yaw), 0, -sin(walk_yaw))
				cam.global_position += (fwd * axis.y + right * axis.x) * speed * real_delta
			_apply_walk_camera()
			if delta > 0.0:
				velocity = velocity.lerp((cam.global_position - prev_cam_pos) / maxf(real_delta, 0.001), 0.3)
	_update_telemetry()
	js_timer += real_delta
	if js_timer > 0.4:
		js_timer = 0.0
		_publish_state()

func _update_telemetry() -> void:
	var p := cam.global_position
	var ground: float = builder.sample_y(clampf(p.x, float(builder.extent["west"]), float(builder.extent["east"])),
		clampf(-p.z, float(builder.extent["south"]), float(builder.extent["north"])))
	var agl_ft := maxf(0.0, (p.y - ground) / builder.ve) * 3.28084
	var fwd := -cam.global_transform.basis.z
	var heading := fposmod(rad_to_deg(atan2(fwd.x, -fwd.z)), 360.0)
	var knots := velocity.length() * 1.94384
	var mode_name: String = ["HELICOPTER", "FLYING IN", "WALK", "TAKING OFF"][mode]
	telemetry.text = "%s   AGL %d ft   HDG %03d°   %d kt" % [mode_name, int(round(agl_ft)), int(round(heading)) % 360, int(round(knots))]

func _publish_state() -> void:
	if OS.has_feature("web"):
		var p := cam.global_position
		var mode_name: String = ["HELICOPTER", "FLYING_IN", "WALK", "TAKING_OFF"][mode]
		JavaScriptBridge.eval(
			"window.__viewer={mode:'%s',x:%f,y:%f,z:%f,yaw:%f,elev:%f,dist:%f};" %
			[mode_name, p.x, p.y, p.z, yaw, elev, dist], true)

# ---------------------------------------------------------------- HUD
func _style(bg: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.corner_radius_top_left = 10; s.corner_radius_top_right = 10
	s.corner_radius_bottom_left = 10; s.corner_radius_bottom_right = 10
	s.content_margin_left = 14; s.content_margin_right = 14
	s.content_margin_top = 10; s.content_margin_bottom = 10
	return s

func _btn(text: String, font_size: int = 16) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", font_size)
	b.add_theme_stylebox_override("normal", _style(Color(0.07, 0.11, 0.19, 0.88)))
	b.add_theme_stylebox_override("hover", _style(Color(0.13, 0.20, 0.33, 0.95)))
	b.add_theme_stylebox_override("pressed", _style(Color(0.20, 0.32, 0.52, 0.98)))
	b.add_theme_color_override("font_color", Color(0.93, 0.96, 1.0))
	return b

func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	title_label = Label.new()
	title_label.text = "HELICOPTER PARCEL VIEWER SKILL"
	title_label.add_theme_font_size_override("font_size", 20)
	title_label.add_theme_color_override("font_color", Color.WHITE)
	title_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	title_label.add_theme_constant_override("shadow_offset_x", 2)
	title_label.add_theme_constant_override("shadow_offset_y", 2)
	title_label.position = Vector2(16, 12)
	layer.add_child(title_label)
	telemetry = Label.new()
	telemetry.add_theme_font_size_override("font_size", 16)
	telemetry.add_theme_color_override("font_color", Color(0.96, 0.80, 0.42))
	telemetry.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	telemetry.add_theme_constant_override("shadow_offset_x", 2)
	telemetry.add_theme_constant_override("shadow_offset_y", 2)
	telemetry.position = Vector2(16, 42)
	layer.add_child(telemetry)
	hint_label = Label.new()
	hint_label.text = "Drag to orbit · scroll/pinch to zoom · WASD to fly"
	hint_label.add_theme_font_size_override("font_size", 14)
	hint_label.add_theme_color_override("font_color", Color(0.85, 0.90, 0.98, 0.9))
	hint_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	hint_label.add_theme_constant_override("shadow_offset_x", 1)
	hint_label.add_theme_constant_override("shadow_offset_y", 1)
	hint_label.position = Vector2(16, 68)
	layer.add_child(hint_label)

	# Top-right toggles + panels
	var toggles := HBoxContainer.new()
	toggles_box = toggles
	toggles.name = "Toggles"
	toggles.set_anchors_preset(Control.PRESET_TOP_LEFT)
	toggles.alignment = BoxContainer.ALIGNMENT_END
	toggles.add_theme_constant_override("separation", 8)
	layer.add_child(toggles)
	var site_btn := _btn("Site Data")
	var layers_btn := _btn("Layers")
	toggles.add_child(site_btn)
	toggles.add_child(layers_btn)
	site_btn.pressed.connect(func() -> void:
		site_panel.visible = not site_panel.visible
		if site_panel.visible: layers_panel.visible = false)
	layers_btn.pressed.connect(func() -> void:
		layers_panel.visible = not layers_panel.visible
		if layers_panel.visible: site_panel.visible = false)

	site_panel = PanelContainer.new()
	site_panel.add_theme_stylebox_override("panel", _style(Color(0.04, 0.07, 0.13, 0.92)))
	var site_text := Label.new()
	var lines: Array = ["SITE DATA"]
	for row in builder.data.get("summary", []):
		lines.append("%s: %s" % [row[0], row[1]])
	site_text.text = "\n".join(lines)
	site_text.add_theme_font_size_override("font_size", 15)
	site_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	site_text.custom_minimum_size = Vector2(304, 0)
	site_text.add_theme_color_override("font_color", Color(0.92, 0.95, 1.0))
	site_panel.add_child(site_text)
	layer.add_child(site_panel)

	layers_panel = PanelContainer.new()
	layers_panel.add_theme_stylebox_override("panel", _style(Color(0.04, 0.07, 0.13, 0.92)))
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 6)
	var lh := Label.new()
	lh.text = "LAYERS"
	lh.add_theme_font_size_override("font_size", 16)
	lh.add_theme_color_override("font_color", Color.WHITE)
	lv.add_child(lh)
	for def in LAYER_DEFS:
		var cb := CheckBox.new()
		cb.text = def[1]
		cb.button_pressed = true
		cb.add_theme_font_size_override("font_size", 15)
		cb.add_theme_color_override("font_color", Color(0.92, 0.95, 1.0))
		var key: String = def[0]
		cb.toggled.connect(func(on: bool) -> void:
			if key == "helicopter":
				rig.visible = on and mode != Mode.WALK
				if on and mode == Mode.HELICOPTER:
					rig.set_fade(1.0)
			else:
				builder.set_layer_visible(key, on))
		layer_checks[key] = cb
		lv.add_child(cb)
	layers_panel.add_child(lv)
	layer.add_child(layers_panel)

	# Helicopter zoom / reset controls
	heli_controls = HBoxContainer.new()
	heli_controls.add_theme_constant_override("separation", 8)
	var zin := _btn("Zoom +")
	var zout := _btn("Zoom −")
	var reset := _btn("Reset view")
	zin.pressed.connect(func() -> void: dist = clampf(dist * 0.8, span * 0.12, span * 2.4))
	zout.pressed.connect(func() -> void: dist = clampf(dist * 1.25, span * 0.12, span * 2.4))
	reset.pressed.connect(func() -> void:
		target = home_target; yaw = home_yaw; elev = home_elev; dist = home_dist)
	heli_controls.add_child(zin)
	heli_controls.add_child(zout)
	heli_controls.add_child(reset)
	layer.add_child(heli_controls)

	# Mobile D-pad (walk mode)
	dpad_box = GridContainer.new()
	dpad_box.columns = 3
	dpad_box.add_theme_constant_override("h_separation", 6)
	dpad_box.add_theme_constant_override("v_separation", 6)
	var cells := [["", Vector2.ZERO], ["W", Vector2(0, 1)], ["", Vector2.ZERO],
		["A", Vector2(-1, 0)], ["S", Vector2(0, -1)], ["D", Vector2(1, 0)]]
	for cell in cells:
		if cell[0] == "":
			var sp := Control.new()
			sp.custom_minimum_size = Vector2(58, 58)
			dpad_box.add_child(sp)
		else:
			var b := _btn(cell[0], 22)
			b.custom_minimum_size = Vector2(58, 58)
			var v: Vector2 = cell[1]
			b.button_down.connect(func() -> void: dpad = v)
			b.button_up.connect(func() -> void:
				if dpad == v: dpad = Vector2.ZERO)
			dpad_box.add_child(b)
	dpad_box.visible = false
	layer.add_child(dpad_box)

	# Primary CTA
	cta = _btn("Fly-in and Land", 22)
	cta.add_theme_stylebox_override("normal", _style(Color(0.85, 0.55, 0.10, 0.96)))
	cta.add_theme_stylebox_override("hover", _style(Color(0.96, 0.65, 0.14, 0.98)))
	cta.add_theme_stylebox_override("pressed", _style(Color(0.75, 0.46, 0.06, 0.98)))
	cta.add_theme_color_override("font_color", Color(0.08, 0.06, 0.02))
	cta.pressed.connect(func() -> void:
		if mode == Mode.HELICOPTER:
			start_fly_in()
		elif mode == Mode.WALK:
			start_take_off())
	layer.add_child(cta)

func _layout_hud() -> void:
	var vp := get_viewport().get_visible_rect().size
	var narrow := vp.x < 700.0 or vp.x < vp.y
	title_label.add_theme_font_size_override("font_size", 16 if narrow else 20)
	telemetry.add_theme_font_size_override("font_size", 13 if narrow else 16)
	hint_label.visible = not narrow
	# Toggles top-right
	var toggles := toggles_box
	if toggles:
		toggles.position = Vector2(vp.x - 232, 12)
		toggles.size = Vector2(216, 44)
	# Panels under toggles; collapsed by default on narrow screens
	for panel in [site_panel, layers_panel]:
		panel.position = Vector2(maxf(8.0, vp.x - (352.0 if not narrow else vp.x - 16.0)), 64)
		panel.size = Vector2(336 if not narrow else vp.x - 16.0, 0)
	if narrow:
		site_panel.visible = false
		layers_panel.visible = false
	else:
		site_panel.visible = true
		layers_panel.visible = false
	# CTA: centered on desktop, full-width thumb bar on mobile
	if narrow:
		cta.position = Vector2(12, vp.y - 76)
		cta.size = Vector2(vp.x - 24, 62)
	else:
		cta.position = Vector2(vp.x * 0.5 - 170, vp.y - 84)
		cta.size = Vector2(340, 60)
	heli_controls.position = Vector2(16, vp.y - (150 if narrow else 76))
	dpad_box.position = Vector2(16, vp.y - 76 - 128)
