class_name ContextLayer
extends Node3D
## Rokehan context layer: buildings + nearby terrain only.
## Per-deal manual GLB export (no API). GLB is loaded via file picker /
## user-supplied path only — never bundled in this public repo.
## Attribution: © OpenStreetMap contributors (ODbL) — keep visible when on.
## Heights are estimated context only, never survey/feasibility evidence.

const MAX_ACRES := 5.0
const MAX_SPAN_M := 500.0
const KEEP := ["buildings", "buildingsDetail", "buildingsMid", "roofStruct", "ground", "Ground"]
const ATTRIBUTION := "© OpenStreetMap contributors"

var parcel_acres := -1.0
var parcel_span_m := -1.0
var override_on := false
var _root: Node3D

func gate_allows() -> bool:
	if override_on:
		return true
	if parcel_acres > MAX_ACRES:
		return false
	if parcel_span_m > MAX_SPAN_M:
		return false
	return true

func set_parcel_size(acres: float, span_m: float) -> void:
	parcel_acres = acres
	parcel_span_m = span_m
	visible = gate_allows() and _root != null

func load_context_glb(path: String) -> bool:
	# User-picked GLB only. Large parcel: stays in current state unless override.
	if not gate_allows():
		push_warning("Context layer off: parcel >5ac or >500m (toggle to override)")
		return false
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_file(path, state) != OK:
		return false
	_root = doc.generate_scene(state)
	if _root == null:
		return false
	_filter(_root)
	add_child(_root)
	visible = true
	return true

func _filter(node: Node) -> void:
	for child in node.get_children():
		if child is MeshInstance3D:
			var keep := false
			for prefix in KEEP:
				if child.name.begins_with(prefix):
					keep = true
			child.visible = keep
		_filter(child)
