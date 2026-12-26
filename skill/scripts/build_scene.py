#!/usr/bin/env python3
"""Resolve a parcel (APN / GPS / address) and build sanitized scene_clean.json
+ ortho.jpg for the Helicopter Parcel Viewer Skill. Stdlib + requests + Pillow.

Privacy: owner names and mailing addresses are NEVER written to scene output.
Public GIS is a visualization basis, not a survey.
"""
import argparse, io, json, math, sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
import requests

NC_PARCELS = ("https://services.gis.nc.gov/secure/rest/services/"
              "NC1Map_Parcels/FeatureServer/1/query")
CENSUS = "https://geocoding.geo.census.gov/geocoder/locations/onelineaddress"
EPQS = "https://epqs.nationalmap.gov/v1/json"
ESRI_TILES = ("https://server.arcgisonline.com/ArcGIS/rest/services/"
              "World_Imagery/MapServer/tile/{z}/{y}/{x}")
OVERPASS = "https://overpass-api.de/api/interpreter"
FEMA = ("https://hazards.fema.gov/arcgis/rest/services/public/NFHL/"
        "MapServer/28/query")
NWI = ("https://fwspublicservices.wim.usgs.gov/wetlandsmapservice/rest/"
       "services/Wetlands/MapServer/0/query")
HDR = {"User-Agent": "godot-parcel-heli-viewer/1.0 (parcel visualization)"}
R_EARTH = 6371008.8

def get(url, **kw):
    r = requests.get(url, headers=HDR, timeout=60, **kw); r.raise_for_status()
    return r

NC_BBOX = (33.8, -84.4, 36.7, -75.4)  # lat_min, lon_min, lat_max, lon_max
def require_nc(lat, lon, what="input"):
    if not (NC_BBOX[0] <= lat <= NC_BBOX[2] and NC_BBOX[1] <= lon <= NC_BBOX[3]):
        raise SystemExit(f"NC-only skill: {what} ({lat},{lon}) is outside North Carolina. Refused.")
def geocode(address):
    j = get(CENSUS, params={"address": address, "benchmark": "Public_AR_Current",
                            "format": "json"}).json()
    m = j["result"]["addressMatches"]
    if not m: raise SystemExit(f"No Census geocode match for: {address}")
    c = m[0]["coordinates"]; require_nc(c["y"], c["x"], "address")
    return c["y"], c["x"], m[0]["matchedAddress"]

def nc_parcel(apn=None, lat=None, lon=None):
    p = {"outFields": "parno,cntyname,gisacres,parusedesc,saledatetx,structyear",
         "returnGeometry": "true", "outSR": 4326, "f": "geojson"}
    if apn: p["where"] = f"parno='{apn}'"
    else:
        p.update(where="1=1", geometry=f"{lon},{lat}",
                 geometryType="esriGeometryPoint", inSR=4326,
                 spatialRel="esriSpatialRelIntersects")
    feats = get(NC_PARCELS, params=p).json().get("features", [])
    if not feats: raise SystemExit("No NC parcel found for that input.")
    if len(feats) > 1 and apn:
        print(f"warning: {len(feats)} parcels share APN; using largest", file=sys.stderr)
        feats.sort(key=lambda f: -(f["properties"].get("gisacres") or 0))
    return feats[0]

def nc_neighbors(bbox):
    p = {"where": "1=1", "outFields": "parno", "returnGeometry": "true",
         "outSR": 4326, "f": "geojson",
         "geometry": ",".join(str(v) for v in bbox),
         "geometryType": "esriGeometryEnvelope", "inSR": 4326,
         "spatialRel": "esriSpatialRelIntersects", "resultRecordCount": 400}
    return get(NC_PARCELS, params=p).json().get("features", [])

def ring_of(geom):
    if geom["type"] == "Polygon": return geom["coordinates"][0]
    polys = geom["coordinates"]  # MultiPolygon: largest ring wins
    return max((p[0] for p in polys), key=len)

class Projector:
    """Local tangent-plane meters around (lat0, lon0)."""
    def __init__(self, lat0, lon0):
        self.lat0, self.lon0 = lat0, lon0
        self.kx = math.radians(1) * R_EARTH * math.cos(math.radians(lat0))
        self.ky = math.radians(1) * R_EARTH
    def xy(self, lon, lat):
        return [round((lon - self.lon0) * self.kx, 2),
                round((lat - self.lat0) * self.ky, 2)]
    def lonlat(self, x, y):
        return self.lon0 + x / self.kx, self.lat0 + y / self.ky

def dem_grid(proj, ext, n=28):
    """Terrain from AWS Terrarium tiles (SRTM/3DEP-derived, fast, no key);
    USGS EPQS is the documented alternative. Flat + warning on failure."""
    from PIL import Image
    zoom = 14
    def tile_xy(lon, lat):
        nn = 2 ** zoom
        return ((lon + 180) / 360 * nn,
                (1 - math.log(math.tan(math.radians(lat)) +
                 1 / math.cos(math.radians(lat))) / math.pi) / 2 * nn)
    lon_w, lat_n = proj.lonlat(ext["west"], ext["north"])
    lon_e, lat_s = proj.lonlat(ext["east"], ext["south"])
    x0, y0 = tile_xy(lon_w, lat_n); x1, y1 = tile_xy(lon_e, lat_s)
    img = Image.new("RGB", (int((x1-x0)*256)+256, int((y1-y0)*256)+256))
    got = 0
    for tx in range(int(x0), int(x1)+1):
        for ty in range(int(y0), int(y1)+1):
            try:
                t = Image.open(io.BytesIO(get(
                    f"https://s3.amazonaws.com/elevation-tiles-prod/terrarium/{zoom}/{tx}/{ty}.png"
                    ).content)).convert("RGB")
                img.paste(t, (int((tx-x0)*256), int((ty-y0)*256))); got += 1
            except Exception:
                pass
    if not got:
        print("warning: DEM unavailable, flat terrain", file=sys.stderr)
        return [[0.0]*n for _ in range(n)], 0.0, 0.0
    px = img.load(); grid = []
    for r in range(n):
        row = []
        for c in range(n):
            ix = min(img.width-1, int(c/(n-1)*(x1-x0)*256))
            iy = min(img.height-1, int(r/(n-1)*(y1-y0)*256))
            R, G, B = px[ix, iy]
            row.append(round((R*256 + G + B/256.0) - 32768, 2))
        grid.append(row)
    vals = [v for row in grid for v in row]
    return grid, min(vals), max(vals)

def ortho(proj, ext, out_path, zoom=17):
    from PIL import Image
    def tile(lon, lat):
        n = 2 ** zoom
        return ((lon + 180) / 360 * n,
                (1 - math.log(math.tan(math.radians(lat)) +
                 1 / math.cos(math.radians(lat))) / math.pi) / 2 * n)
    lon_w, lat_n = proj.lonlat(ext["west"], ext["north"])
    lon_e, lat_s = proj.lonlat(ext["east"], ext["south"])
    x0, y0 = tile(lon_w, lat_n); x1, y1 = tile(lon_e, lat_s)
    img = Image.new("RGB", (int((x1 - x0) * 256), int((y1 - y0) * 256)))
    for tx in range(int(x0), int(x1) + 1):
        for ty in range(int(y0), int(y1) + 1):
            try:
                t = Image.open(io.BytesIO(get(ESRI_TILES.format(
                    z=zoom, y=ty, x=tx)).content)).convert("RGB")
                img.paste(t, (int((tx - x0) * 256), int((ty - y0) * 256)))
            except Exception:
                pass
    img.thumbnail((2048, 2048)); img.save(out_path, quality=85)
    return img.size

def osm_roads_buildings(bbox):
    s, w, n, e = bbox[1], bbox[0], bbox[3], bbox[2]
    q = (f'[out:json][timeout:60];(way["highway"]({s},{w},{n},{e});'
         f'way["building"]({s},{w},{n},{e}););out geom;')
    try:
        els = requests.post(OVERPASS, data={"data": q}, headers=HDR,
                            timeout=90).json()["elements"]
    except Exception as ex:
        print(f"warning: OSM unavailable ({ex})", file=sys.stderr); return [], []
    roads, massing = [], []
    for el in els:
        pts = [(g["lon"], g["lat"]) for g in el.get("geometry", [])]
        if not pts: continue
        if "highway" in el.get("tags", {}): roads.append(pts)
        else: massing.append(pts)
    return roads, massing

def flood_zone(lat, lon):
    try:
        j = get(FEMA, params={"geometry": f"{lon},{lat}",
                "geometryType": "esriGeometryPoint", "inSR": 4326,
                "spatialRel": "esriSpatialRelIntersects",
                "outFields": "FLD_ZONE,ZONE_SUBTY", "returnGeometry": "false",
                "f": "json"}).json()
        a = j["features"][0]["attributes"]
        return f"Zone {a['FLD_ZONE']}" + (f" — {a['ZONE_SUBTY']}" if a.get("ZONE_SUBTY") else "")
    except Exception:
        return "Unknown (FEMA NFHL check failed)"

def wetlands(proj, bbox):
    try:
        j = get(NWI, params={"geometry": ",".join(str(v) for v in bbox),
                "geometryType": "esriGeometryEnvelope", "inSR": 4326,
                "spatialRel": "esriSpatialRelIntersects",
                "outFields": "WETLAND_TYPE", "returnGeometry": "true",
                "outSR": 4326, "f": "geojson"}).json()
        out = []
        for f in j.get("features", [])[:20]:
            ring = [proj.xy(lon, lat) for lon, lat in ring_of(f["geometry"])]
            out.append({"type": f["properties"].get("WETLAND_TYPE", "Wetland"),
                        "ring": ring})
        return out
    except Exception:
        return []

def frontage_ft(subject_xy, roads_xy):
    """Subject edges within 15 m of a road polyline = mapped frontage.
    0 ft is a flag (possible landlocked), not proof of no legal access."""
    def seg_dist(p, a, b):
        ax, ay, bx, by, px, py = *a, *b, *p
        dx, dy = bx - ax, by - ay
        t = 0 if dx == dy == 0 else max(0, min(1, ((px-ax)*dx+(py-ay)*dy)/(dx*dx+dy*dy)))
        return math.hypot(px-(ax+t*dx), py-(ay+t*dy))
    edges, total = [], 0.0
    for i in range(len(subject_xy) - 1):
        a, b = subject_xy[i], subject_xy[i + 1]
        mid = [(a[0]+b[0])/2, (a[1]+b[1])/2]
        if any(seg_dist(mid, r[j], r[j+1]) < 15
               for r in roads_xy for j in range(len(r) - 1)):
            edges.append([a, b]); total += math.hypot(b[0]-a[0], b[1]-a[1])
    return edges, total * 3.28084

def centroid(ring):
    return [sum(p[0] for p in ring)/len(ring), sum(p[1] for p in ring)/len(ring)]

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--apn"); ap.add_argument("--gps", help="'lat,lon'")
    ap.add_argument("--address"); ap.add_argument("--county", default="")
    ap.add_argument("--pad-m", type=float, default=350)
    ap.add_argument("--out", default="scene_out")
    a = ap.parse_args()
    if a.address and not (a.apn or a.gps):
        lat, lon, matched = geocode(a.address); print("geocoded:", matched)
        feat = nc_parcel(lat=lat, lon=lon)
    elif a.gps:
        lat, lon = (float(v) for v in a.gps.split(","))
        require_nc(lat, lon, "GPS")
        feat = nc_parcel(lat=lat, lon=lon)
    elif a.apn:
        feat = nc_parcel(apn=a.apn)
    else:
        ap.error("give --apn, --gps, or --address")
    props = feat["properties"]; ring_ll = ring_of(feat["geometry"])
    clat = sum(p[1] for p in ring_ll)/len(ring_ll)
    clon = sum(p[0] for p in ring_ll)/len(ring_ll)
    proj = Projector(clat, clon)
    subject = [proj.xy(lon, lat) for lon, lat in ring_ll]
    xs = [p[0] for p in subject]; ys = [p[1] for p in subject]
    ext = {"west": min(xs)-a.pad_m, "east": max(xs)+a.pad_m,
           "south": min(ys)-a.pad_m, "north": max(ys)+a.pad_m}
    lon_w, lat_s = proj.lonlat(ext["west"], ext["south"])
    lon_e, lat_n = proj.lonlat(ext["east"], ext["north"])
    bbox = [lon_w, lat_s, lon_e, lat_n]
    neighbors = []
    for f in nc_neighbors(bbox):
        if f["properties"].get("parno") == props.get("parno"): continue
        neighbors.append([proj.xy(lon, lat) for lon, lat in ring_of(f["geometry"])])
    roads_ll, bld_ll = osm_roads_buildings(bbox)
    roads = [[proj.xy(lon, lat) for lon, lat in r] for r in roads_ll]
    massing = []
    for b in bld_ll:
        pts = [proj.xy(lon, lat) for lon, lat in b]
        bx = [p[0] for p in pts]; by = [p[1] for p in pts]
        massing.append({"center": centroid(pts),
                        "w": round(max(bx)-min(bx), 2), "d": round(max(by)-min(by), 2),
                        "h": 6.0})
    f_edges, f_ft = frontage_ft(subject, roads)
    grid, z_min, z_max = dem_grid(proj, ext)
    acres = props.get("gisacres") or 0
    summary = [
        ["Parcel", f"{props.get('parno','')} ({props.get('cntyname','')} County, NC)"],
        ["Acreage", f"{acres:.2f} ac (GIS)"],
        ["Land use", props.get("parusedesc") or "Unknown"],
        ["Flood zone", flood_zone(clat, clon)],
        ["Mapped road frontage", f"{f_ft:.0f} ft" + (" — ACCESS FLAG: no mapped frontage; verify legal access/easement" if f_ft < 1 else "")],
        ["Elevation range", f"{z_min:.0f}–{z_max:.0f} m (Terrarium DEM sample)"],
        ["Basis", "Public GIS visualization — not a survey"],
    ]
    scene = {"extent": ext, "dem_extent": ext, "dem_grid": grid,
             "z_min": z_min, "z_max": z_max, "ve": 2.0,
             "subject_ring": subject, "neighbors": neighbors, "roads": roads,
             "frontage_edges": f_edges, "wetlands": wetlands(proj, bbox),
             "massing": massing, "landing": centroid(subject),
             "summary": summary,
             "sources": [
               ["NC parcel GIS", "https://services.gis.nc.gov/secure/rest/services/NC1Map_Parcels/FeatureServer/1"],
               ["USGS 3DEP elevation", "https://epqs.nationalmap.gov/v1/json"],
               ["Esri World Imagery", "https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer"],
               ["OpenStreetMap roads/buildings", "https://www.openstreetmap.org"],
               ["FEMA NFHL flood", "https://hazards.fema.gov/arcgis/rest/services/public/NFHL/MapServer/28"],
               ["USFWS NWI wetlands", "https://fwspublicservices.wim.usgs.gov/wetlandsmapservice/rest/services/Wetlands/MapServer/0"]],
             "parcel": {"apn": props.get("parno"), "county": props.get("cntyname"),
                        "acres": acres, "use": props.get("parusedesc"),
                        "lat": clat, "lon": clon, "frontage_ft": round(f_ft),
                        "flood": summary[3][1], "z_min": z_min, "z_max": z_max}}
    out = Path(a.out); out.mkdir(parents=True, exist_ok=True)
    (out / "scene_clean.json").write_text(json.dumps(scene))
    size = ortho(proj, ext, out / "ortho.jpg")
    print(json.dumps({"parcel": props.get("parno"), "acres": acres,
                      "neighbors": len(neighbors), "roads": len(roads),
                      "buildings": len(massing), "frontage_ft": round(f_ft),
                      "ortho_px": size, "out": str(out)}, indent=1))

if __name__ == "__main__":
    main()
