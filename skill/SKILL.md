---
name: godot-parcel-heli-viewer
description: Helicopter Parcel Viewer Skill — build a Godot 4.x helicopter flyover for any North Carolina land parcel from an address, parcel/APN number, or GPS coordinates — orbit aerial, Fly-in and Land, eye-level walk mode, Take Off, layer toggles — exported for the web. Use when asked to fly, walk, or visualize a parcel/lot in 3D, or to reproduce the coastal NC subdivision flyover for a new NC parcel.
summary: Helicopter Parcel Viewer Skill — Godot helicopter flyover + walk mode for any parcel by address, APN, or GPS.
version: 1.0.0
tags: [godot, parcel, land, 3d, gis, helicopter, flyover]
keywords: [parcel viewer, godot, flyover, APN, GIS, terrain, ortho]
use_cases: [fly a parcel before visiting, walk a lot at eye level, share a web 3D parcel review]
---

# Helicopter Parcel Viewer Skill

Reproduces the proven coastal-NC subdivision flyover (Godot 4.8, GL
Compatibility, single-threaded web export) for any parcel. Helicopter orbit,
**Fly-in and Land** to an amber H helipad, walk mode, **Take Off**, Site Data
and Layers panels, sound toggle.

## Workflow
1. **Resolve the parcel.** NC: statewide NC1Map Parcels ArcGIS by APN or
   point-in-polygon GPS. Address first goes through the free Census geocoder.
   **NC-only:** out-of-state address/GPS is refused plainly by the script;
   never substitute another state's GIS. Ambiguous match: stop and show
   candidates, never guess.
2. **Build the scene** (sanitized — owner names/mailing never written):
   `python3 scripts/build_scene.py --apn 3514-44-3157 --out scene_out`
   or `--gps "35.35,-81.00"` or `--address "123 Main St, City, NC"`.
   Pulls parcel + neighbor rings, USGS 3DEP elevation grid, Esri World
   Imagery ortho, OSM roads/buildings, FEMA flood zone, USFWS wetlands,
   mapped road frontage. Output: `scene_clean.json` + `ortho.jpg`.
3. **Generate the project:**
   `python3 scripts/generate_project.py --scene scene_out --out my-parcel/project`
   Copies `template/` (proven scenes/scripts) and drops in the scene data.
4. **Export for web** (Godot 4.x editor + matching export templates):
   `GODOT=/path/to/godot scripts/export_web.sh my-parcel/project`
5. **Property PDF:** `python3 scripts/property_report.py --scene scene_out
   [--comps comps.json]` writes `property-report.pdf` beside the flyover:
   parcel summary, access/frontage flag, flood/wetlands, terrain, comp
   addresses with source URLs when comps are supplied, unknowns, clickable
   source for every data point, not-a-survey disclaimer, no owner mailing.
   Include `--contacts contacts.json` researched per parcel: (1) utility
   providers (water/sewer, electric, gas), (2) county environmental health /
   NC onsite-wastewater authority for septic, (3) nearby septic servicing
   companies — name, phone, website URL each, verified on official/provider
   pages; Unknown with search trail if not found, never invented.
6. **Serve + verify:** `cd web-export && python3 -m http.server 8000`, open
   localhost, screenshot helicopter / fly-in / walk views, check the parcel
   ring sits on the right ground and the summary panel matches the parcel.
   `file://` will not load wasm/pck. No COOP/COEP headers needed.

## Scene schema (scene_clean.json, local tangent-plane meters)
extent, dem_extent, dem_grid (row 0 = north), z_min/z_max, ve (vertical
exaggeration, default 2.0), subject_ring, neighbors, roads, frontage_edges,
wetlands [{type, ring}], massing [{center, w, d, h}], landing [x, y],
summary [[label, value], ...]. GIS X→Godot +X (east), GIS Y→−Z (north).

## Boundaries — state these every run
- Public GIS/DEM/ortho visualization, **not a survey**, not a legal replica,
  not proof of buildability, utilities, or zoning.
- 0 ft mapped frontage is an **access flag** (possible landlocked parcel),
  not proof of no legal access — recorded easements live in deeds/title.
- Strip owner names, mailing addresses, and contact data before the project
  is generated; the summary panel carries parcel facts only.
- Imagery/DEM dates vary by source; report source + unknowns, never invent.
- Never publish/deploy the export without the operator's approval for that
  destination.
