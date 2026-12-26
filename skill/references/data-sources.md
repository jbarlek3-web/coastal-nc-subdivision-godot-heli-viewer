# Data sources
- NC parcels: services.gis.nc.gov NC1Map_Parcels FeatureServer/1 (parno,
  cntyname, gisacres, parusedesc). NC-only by design: out-of-state inputs
  are refused, no other-state GIS fallback.
- Address geocode: Census geocoder (free, no key). GPS: point-in-polygon.
- Elevation: USGS EPQS (3DEP) point samples, 28x28 grid, meters. OpenTopography
  DEM download is the higher-resolution alternative when a key is available.
- Ortho: Esri World Imagery tiles stitched to extent (date is mosaic/unknown).
- Roads/buildings: OpenStreetMap Overpass. Flood: FEMA NFHL layer 28.
  Wetlands: USFWS NWI MapServer/0 (screening only, not delineation).
- Frontage: subject edges within 15 m of an OSM road centerline. Screening
  only; legal access requires deed/title search.
# Export proof (2026-12-25 build)
Godot 4.8 GL Compatibility, Web preset single-threaded (thread_support=false),
include_filter data/*.json,data/*.jpg, canvas_resize_policy=2. Verified:
desktop + phone screenshots of helicopter/fly-in/walk; static host or
python3 -m http.server; no COOP/COEP needed.
