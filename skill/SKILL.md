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


## NC resource URL master (reference)

For North Carolina work, consult `~/workspace/reference/nc-resource-urls/nc-resource-urls-master.csv` (README beside it) before searching the web for NC county/municipal links. Columns: `state,jurisdiction,level,category,title,url,status,notes,date_checked`; 15 categories. Most relevant here: parcel_lookup, open_data_gis, floodplain_environmental, utilities, zoning. Prefer `status=current` rows; treat `blocked`/`not_online` per the notes; an empty slot means not verified, not absent. `level` marks the route (municipality/county/state/regional) — never present a county/state route as town-direct. Cite the exact URL used. This CSV is a local reference: if it is absent (e.g. a packaged copy elsewhere), fall back to official-source search and say so.

**Blocked-link fallback (context.dev):** Prefer direct fetch of `status=current` URLs first. When a CSV URL is `status=blocked` (403/bot challenge/rate-limit) or a current URL fetch fails with 403/429, and context.dev is connected in the running environment, use its MCP scrape as a scarce fallback (tested Dec 26, 2026: usable content from Municode, town/county sites, and ordinance PDFs past 403/rate-limit blocks): `python3 ~/workspace/custom-connectors/custom.context-dev-mcp/bin/client.py call-tool --name scrape --arguments-file <json>` with `{"urls":[...up to 5...],"formats":["markdown"],"max_chars":60000}`; read `structuredContent.pages[].markdown` and `errors[]` (connector doc: `~/workspace/custom-connectors/custom.context-dev-mcp/CONNECTOR.md`). Judge content, not transport success: disclaimer, login, security-check, or viewer-shell markdown means still blocked — record it as such and use an alternate official route. Do not use it for rows with no URL/dead links, login-required portals, JS GIS viewers (WebGIS/ArcGIS-style shells), or to defeat logins/access controls; those stay blocked/alternate-route per the CSV notes. Credit discipline: batch up to 5 URLs per call at 1-2 credits per page, and confirm with the user before any bulk or recurring scraping. Cite the exact source URL scraped. If context.dev is not connected here (e.g. a packaged/buyer install), skip this fallback and use alternate official-source search instead — never assume an account or credits exist.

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
5. **PWA (automatic on export):** `export_web.sh` runs
   `scripts/make_pwa.py`, injecting `template/pwa/` — manifest (fullscreen,
   landscape), icons, install prompt, offline badge, and a service worker
   that precaches the engine wasm (~31 MB) + scene pck cache-first, so the
   flyover installs and flies offline after the first online load. State the
   storage size honestly (~35-45 MB). iOS installs via Share > Add to Home
   Screen. Cache is per parcel (`heli-pwa-<parcel-slug>-vN`, stamped by
   `make_pwa.py --slug <parcel> --version N`; `export_web.sh` derives the
   slug from the project path, `PARCEL_SLUG` overrides) so flyovers sharing
   one origin keep separate offline caches and updates evict only their own
   predecessor. Bump `--version` to ship an update.
6. **Property PDF:** `python3 scripts/property_report.py --scene scene_out
   [--comps comps.json]` writes `property-report.pdf` beside the flyover:
   parcel summary, access/frontage flag, flood/wetlands, terrain, comp
   addresses with source URLs when comps are supplied, unknowns, clickable
   source for every data point, not-a-survey disclaimer, no owner mailing.
   Include `--contacts contacts.json` researched per parcel: (1) utility
   providers (water/sewer, electric, gas), (2) county environmental health /
   NC onsite-wastewater authority for septic, (3) nearby septic servicing
   companies — name, phone, website URL each, verified on official/provider
   pages; Unknown with search trail if not found, never invented.
7. **Serve + verify:** `cd web-export && python3 -m http.server 8000`, open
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
