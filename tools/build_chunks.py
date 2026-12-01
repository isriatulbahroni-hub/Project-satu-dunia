#!/usr/bin/env python3
"""Pipeline data peta G1-A2: OSM -> paket chunk untuk game.

Satu perintah menghasilkan:
  <output>/index.json            indeks chunk + parameter grid
  <output>/chunks/<x>_<y>.json   data per chunk
  <output>/quality_report.json   laporan kualitas data

Sumber masukan (pilih satu):
  --bbox w,s,e,n     unduh dari Overpass (dibagi per tile, dengan cache)
  --osm-file berkas  berkas OSM XML lokal (tanpa jaringan)
  --legacy-json berkas  snapshot lama godot/data/central_jakarta_map.json

Skema dan alasan desain: docs/modules/data-pipeline.md.
Hanya memakai pustaka standar Python 3.9+. Keluaran deterministik (tanpa cap waktu).
"""
import argparse
import hashlib
import json
import math
import re
import sys
import time
import urllib.error
import urllib.parse
import urllib.request
import xml.etree.ElementTree as ET
from pathlib import Path

SCHEMA_VERSION = 1

# Grid global tetap (tidak bergantung pada area yang diproses), sehingga
# memperluas area tidak mengubah ID maupun isi chunk yang sudah ada.
GRID_ORIGIN_LAT = -12.0
GRID_ORIGIN_LON = 94.0
GRID_STEP_DEG = 0.0045  # ~500 m
M_PER_DEG_LAT = 111132.0
M_PER_DEG_LON = 111320.0

PILOT_BBOX = (106.805, -6.2075, 106.835, -6.1775)  # Sarinah-Thamrin diperluas, ~11 km2
MAX_AREA_KM2 = 25.0
DEFAULT_TILE_DEG = 0.02
DEFAULT_ENDPOINT = "https://overpass-api.de/api/interpreter"
USER_AGENT = "NusantaraSimulator-G1A2/0.1 (OSM chunk pipeline; github.com/isriatulbahroni-hub/Project-satu-dunia)"

LICENSE = "Open Database License (ODbL) 1.0"
ATTRIBUTION = "\u00a9 OpenStreetMap contributors"

ROAD_CLASSES = {
    "motorway", "motorway_link", "trunk", "trunk_link", "primary", "primary_link",
    "secondary", "secondary_link", "tertiary", "tertiary_link", "unclassified",
    "residential", "living_street", "service", "pedestrian", "footway", "path",
    "cycleway", "steps", "track",
}
MOTOR_CLASSES = {
    "motorway", "motorway_link", "trunk", "trunk_link", "primary", "primary_link",
    "secondary", "secondary_link", "tertiary", "tertiary_link", "unclassified",
    "residential", "living_street", "service",
}
DEFAULT_WIDTH_M = {
    "motorway": 14.0, "trunk": 12.0, "primary": 10.0, "secondary": 8.0, "tertiary": 7.0,
    "unclassified": 6.0, "residential": 5.0, "living_street": 4.0, "service": 3.5,
    "pedestrian": 4.0, "footway": 2.0, "path": 1.5, "cycleway": 2.0, "steps": 2.0, "track": 3.0,
}
DEFAULT_SPEED_KMH = {
    "motorway": 80, "trunk": 60, "primary": 50, "secondary": 40, "tertiary": 40,
    "unclassified": 30, "residential": 30, "living_street": 15, "service": 20,
    "pedestrian": 5, "footway": 5, "path": 5, "cycleway": 15, "steps": 3, "track": 20,
}

# Kategori wajib (tugas G1-A2). Selain itu ada "shop", "clinic", dan "worship" sebagai tambahan.
REQUIRED_PLACE_KINDS = [
    "fuel", "indomaret", "alfamart", "hospital", "puskesmas", "school", "mosque",
    "market", "bank", "atm", "government", "transit",
]

BUILDING_RESIDENTIAL = {
    "house", "residential", "apartments", "detached", "semidetached_house", "terrace",
    "dormitory", "bungalow", "farm", "static_caravan",
}
BUILDING_COMMERCIAL = {"commercial", "office", "retail", "hotel", "supermarket", "kiosk", "shop"}
BUILDING_INDUSTRIAL = {"industrial", "warehouse", "factory", "manufacture"}
BUILDING_RELIGIOUS = {"mosque", "church", "chapel", "temple", "shrine", "cathedral", "synagogue", "religious"}
BUILDING_EDUCATION = {"school", "university", "college", "kindergarten"}
BUILDING_HEALTH = {"hospital", "clinic"}
BUILDING_CIVIC = {"government", "public", "civic", "train_station", "transportation"}
# Fungsi bangunan yang namanya boleh disimpan (usaha/fasilitas publik).
PUBLIC_NAME_FUNCTIONS = {"commercial", "industrial", "health", "education", "religious", "civic"}


# ---------------------------------------------------------------- geometri

def chunk_of(lat, lon):
    return (
        int(math.floor((lon - GRID_ORIGIN_LON) / GRID_STEP_DEG)),
        int(math.floor((lat - GRID_ORIGIN_LAT) / GRID_STEP_DEG)),
    )


def chunk_origin(cx, cy):
    """Titik asal lokal chunk = pusat chunk, (lintang, bujur)."""
    return (
        round(GRID_ORIGIN_LAT + (cy + 0.5) * GRID_STEP_DEG, 7),
        round(GRID_ORIGIN_LON + (cx + 0.5) * GRID_STEP_DEG, 7),
    )


def chunk_bounds(cx, cy):
    """[barat, selatan, timur, utara]."""
    return [
        round(GRID_ORIGIN_LON + cx * GRID_STEP_DEG, 7),
        round(GRID_ORIGIN_LAT + cy * GRID_STEP_DEG, 7),
        round(GRID_ORIGIN_LON + (cx + 1) * GRID_STEP_DEG, 7),
        round(GRID_ORIGIN_LAT + (cy + 1) * GRID_STEP_DEG, 7),
    ]


def project(lat, lon, lat0, lon0):
    """Meter lokal: x ke timur, z ke selatan (utara = -z)."""
    x = (lon - lon0) * M_PER_DEG_LON * math.cos(math.radians(lat0))
    z = -(lat - lat0) * M_PER_DEG_LAT
    return [round(x, 2), round(z, 2)]


def unproject(x, z, lat0, lon0):
    lat = lat0 - z / M_PER_DEG_LAT
    lon = lon0 + x / (M_PER_DEG_LON * math.cos(math.radians(lat0)))
    return lat, lon


def segment_length_m(a, b):
    dy = (b[0] - a[0]) * M_PER_DEG_LAT
    dx = (b[1] - a[1]) * M_PER_DEG_LON * math.cos(math.radians((a[0] + b[0]) / 2.0))
    return math.hypot(dx, dy)


def polyline_length_m(points):
    return sum(segment_length_m(points[i - 1], points[i]) for i in range(1, len(points)))


def polygon_area_m2(ring):
    if len(ring) < 3:
        return 0.0
    lat0 = sum(p[0] for p in ring) / len(ring)
    cos0 = math.cos(math.radians(lat0))
    pts = [(p[1] * M_PER_DEG_LON * cos0, p[0] * M_PER_DEG_LAT) for p in ring]
    total = 0.0
    for i in range(len(pts)):
        x1, y1 = pts[i]
        x2, y2 = pts[(i + 1) % len(pts)]
        total += x1 * y2 - x2 * y1
    return abs(total) / 2.0


def centroid(points):
    return (sum(p[0] for p in points) / len(points), sum(p[1] for p in points) / len(points))


def densify_chunks(points, step_m=25.0):
    """Himpunan chunk yang dilewati garis (disampel tiap ~25 m)."""
    keys = set()
    for i, (lat, lon) in enumerate(points):
        keys.add(chunk_of(lat, lon))
        if i == 0:
            continue
        plat, plon = points[i - 1]
        n = max(1, int(math.ceil(segment_length_m(points[i - 1], (lat, lon)) / step_m)))
        for k in range(1, n):
            t = k / n
            keys.add(chunk_of(plat + (lat - plat) * t, plon + (lon - plon) * t))
    return keys


def bbox_chunks(points):
    lats = [p[0] for p in points]
    lons = [p[1] for p in points]
    x0, y0 = chunk_of(min(lats), min(lons))
    x1, y1 = chunk_of(max(lats), max(lons))
    return {(x, y) for x in range(x0, x1 + 1) for y in range(y0, y1 + 1)}


def id_key(osm_id):
    kind, _, number = osm_id.partition("/")
    return (kind, int(number))


# ---------------------------------------------------------------- tag

def number_of(value):
    match = re.match(r"\s*(\d+(?:\.\d+)?)", value or "")
    return float(match.group(1)) if match else 0.0


def parse_speed(value):
    """maxspeed -> km/jam (int) atau None."""
    match = re.match(r"\s*(\d+(?:\.\d+)?)\s*(mph)?", value or "")
    if not match:
        return None
    speed = float(match.group(1))
    if match.group(2):
        speed *= 1.609344
    return int(round(speed)) if speed > 0 else None


def parse_lanes(value):
    match = re.match(r"\s*(\d+)", value or "")
    return int(match.group(1)) if match and int(match.group(1)) > 0 else None


def parse_oneway(tags):
    value = (tags.get("oneway") or "").lower()
    if value in ("yes", "1", "true"):
        return "yes"
    if value in ("-1", "reverse"):
        return "reverse"
    if tags.get("junction") in ("roundabout", "circular"):
        return "yes"
    return "no"


# ---------------------------------------------------------------- rekaman fitur

def road_record(osm_id, tags, points):
    hw = tags.get("highway", "")
    lanes = parse_lanes(tags.get("lanes"))
    width = number_of(tags.get("width"))
    if width > 0:
        width_source = "tag"
    elif lanes and hw in MOTOR_CLASSES:
        width, width_source = lanes * 3.0, "lanes"
    else:
        width, width_source = DEFAULT_WIDTH_M.get(hw.replace("_link", ""), 4.0), "estimated"
    speed = parse_speed(tags.get("maxspeed"))
    if speed:
        speed_source = "tag"
    else:
        speed, speed_source = DEFAULT_SPEED_KMH.get(hw.replace("_link", ""), 20), "estimated"
    return {
        "id": osm_id,
        "class": hw,
        "name": tags.get("name", ""),
        "lanes": lanes,
        "width": round(width, 1),
        "width_source": width_source,
        "speed_kmh": speed,
        "speed_source": speed_source,
        "oneway": parse_oneway(tags),
        "access": tags.get("access", ""),
        "foot": tags.get("foot", ""),
        "motor_vehicle": tags.get("motor_vehicle", ""),
        "surface": tags.get("surface", ""),
        "_geom": points,
    }


def building_function(tags):
    b = tags.get("building") or tags.get("building:part", "")
    amenity = tags.get("amenity", "")
    if amenity == "place_of_worship" or b in BUILDING_RELIGIOUS:
        return "religious"
    if amenity in BUILDING_EDUCATION or b in BUILDING_EDUCATION:
        return "education"
    if amenity in {"hospital", "clinic", "doctors"} or b in BUILDING_HEALTH:
        return "health"
    if amenity in {"townhall", "courthouse", "public_building"} or tags.get("office") == "government" or b in BUILDING_CIVIC:
        return "civic"
    if b in BUILDING_RESIDENTIAL and not tags.get("shop"):
        return "residential"
    if b in BUILDING_COMMERCIAL or tags.get("shop") or amenity:
        return "commercial"
    if b in BUILDING_INDUSTRIAL:
        return "industrial"
    return "other"


def building_height(tags):
    height = number_of(tags.get("height"))
    if height > 0:
        return max(3.0, min(120.0, height)), "height"
    levels = number_of(tags.get("building:levels"))
    if levels > 0:
        return max(3.0, min(120.0, levels * 3.0)), "levels"
    if tags.get("building") in {"commercial", "office", "retail", "hotel"}:
        return 12.0, "estimated"
    return 7.5, "estimated"


def building_record(osm_id, tags, ring):
    height, source = building_height(tags)
    function = building_function(tags)
    # Privasi: nama hanya untuk usaha dan fasilitas publik, bukan hunian.
    name = tags.get("name", "") if function in PUBLIC_NAME_FUNCTIONS else ""
    return {
        "id": osm_id,
        "type": tags.get("building") or tags.get("building:part", ""),
        "function": function,
        "name": name,
        "height": round(height, 1),
        "height_source": source,
        "levels": number_of(tags.get("building:levels")),
        "min_height": number_of(tags.get("min_height")),
        "min_level": number_of(tags.get("building:min_level")),
        "part": tags.get("building:part") == "yes",
        "roof_shape": tags.get("roof:shape", ""),
        "roof_height": number_of(tags.get("roof:height")),
        "roof_direction": tags.get("roof:direction", ""),
        "roof_orientation": tags.get("roof:orientation", ""),
        "roof_color": tags.get("roof:colour", tags.get("roof:color", "")),
        "roof_material": tags.get("roof:material", ""),
        "color": tags.get("building:colour", tags.get("building:color", tags.get("colour", tags.get("color", "")))),
        "material": tags.get("building:material", tags.get("material", "")),
        "facade_material": tags.get("building:facade:material", ""),
        "_geom": ring,
    }


def place_kind(tags):
    amenity = tags.get("amenity", "")
    brand = (tags.get("brand") or "").lower()
    name = (tags.get("name") or "").lower()
    if amenity == "fuel":
        return "fuel", "fuel"
    if brand == "indomaret" or "indomaret" in name:
        return "indomaret", tags.get("shop", "convenience")
    if brand == "alfamart" or "alfamart" in name:
        return "alfamart", tags.get("shop", "convenience")
    if "puskesmas" in name:
        return "puskesmas", amenity or tags.get("healthcare", "")
    if amenity == "hospital":
        return "hospital", amenity
    if amenity in {"clinic", "doctors"}:
        return "clinic", amenity
    if amenity in BUILDING_EDUCATION:
        return "school", amenity
    if amenity == "place_of_worship" or tags.get("building") == "mosque":
        if tags.get("religion") == "muslim" or tags.get("building") == "mosque":
            return "mosque", "mosque"
        return "worship", tags.get("religion", "")
    if amenity == "marketplace":
        return "market", amenity
    if amenity == "bank":
        return "bank", amenity
    if amenity == "atm":
        return "atm", amenity
    if tags.get("office") == "government" or amenity in {"townhall", "courthouse", "public_building"}:
        return "government", tags.get("office") or amenity
    if amenity == "bus_station" or tags.get("highway") == "bus_stop" \
            or tags.get("railway") in {"station", "halt", "tram_stop"} \
            or tags.get("public_transport") in {"station", "platform"}:
        return "transit", tags.get("railway") or tags.get("highway") or amenity or tags.get("public_transport")
    if tags.get("shop") in {"convenience", "supermarket", "kiosk"}:
        return "shop", tags["shop"]
    return None


def place_record(osm_id, tags, point):
    found = place_kind(tags)
    if not found:
        return None
    kind, subtype = found
    # Privasi: alamat hanya sampai jalan dan blok/kelurahan; tanpa nomor, telepon, pemilik.
    address = {
        "street": tags.get("addr:street", ""),
        "block": tags.get("addr:suburb", tags.get("addr:neighbourhood", "")),
    }
    return {
        "id": osm_id,
        "kind": kind,
        "subtype": subtype,
        "name": tags.get("name", ""),
        "brand": tags.get("brand", ""),
        "address": address,
        "_geom": point,
    }


def land_kind(tags):
    landuse = tags.get("landuse", "")
    natural = tags.get("natural", "")
    leisure = tags.get("leisure", "")
    if landuse == "paddy" or (landuse == "farmland" and tags.get("crop") == "rice"):
        return "paddy"
    if landuse == "farmland":
        return "farmland"
    if landuse in {"orchard", "vineyard", "plantation"}:
        return "orchard"
    if landuse == "forest" or natural == "wood":
        return "forest"
    if natural == "wetland":
        return "wetland"
    if landuse in {"meadow", "grass", "village_green", "recreation_ground"} or natural in {"grassland", "scrub"}:
        return "grass"
    if leisure in {"park", "garden"}:
        return "park"
    return None


def land_record(osm_id, tags, ring):
    return {
        "id": osm_id,
        "kind": land_kind(tags),
        "name": tags.get("name", "") if tags.get("leisure") in {"park", "garden"} else "",
        "_geom": ring,
    }


# ---------------------------------------------------------------- pembacaan OSM

def new_store():
    return {"nodes": {}, "node_tags": {}, "ways": {}, "relations": set()}


def parse_tags(element):
    return {t.attrib["k"]: t.attrib["v"] for t in element.findall("tag")}


def parse_osm_into(data, store):
    root = ET.fromstring(data)
    for el in root:
        if el.tag == "node":
            nid = el.attrib["id"]
            store["nodes"][nid] = (float(el.attrib["lat"]), float(el.attrib["lon"]))
            tags = parse_tags(el)
            if tags:
                store["node_tags"][nid] = tags
        elif el.tag == "way":
            store["ways"][el.attrib["id"]] = {
                "nds": [nd.attrib["ref"] for nd in el.findall("nd")],
                "tags": parse_tags(el),
            }
        elif el.tag == "relation":
            store["relations"].add(el.attrib["id"])


def extract_features(store):
    feats = {"roads": [], "buildings": [], "places": [], "landcover": []}
    stats = {"ways_missing_nodes": 0, "relations_skipped": len(store["relations"])}
    for nid, tags in store["node_tags"].items():
        place = place_record("node/" + nid, tags, store["nodes"][nid])
        if place:
            feats["places"].append(place)
    for wid, way in store["ways"].items():
        tags = way["tags"]
        if not tags:
            continue
        points = [store["nodes"].get(ref) for ref in way["nds"]]
        if not points or any(p is None for p in points):
            stats["ways_missing_nodes"] += 1
            continue
        osm_id = "way/" + wid
        closed = len(way["nds"]) >= 4 and way["nds"][0] == way["nds"][-1]
        if tags.get("highway") in ROAD_CLASSES and len(points) >= 2:
            feats["roads"].append(road_record(osm_id, tags, points))
        building_type = tags.get("building") or tags.get("building:part", "")
        if building_type and building_type != "no" and closed:
            feats["buildings"].append(building_record(osm_id, tags, points[:-1]))
        if closed and land_kind(tags):
            feats["landcover"].append(land_record(osm_id, tags, points[:-1]))
        place = place_record(osm_id, tags, centroid(points[:-1] if closed else points))
        if place:
            feats["places"].append(place)
    return feats, stats


def load_legacy(path):
    """Snapshot lama (koordinat lokal dari satu titik asal) -> fitur dalam lintang/bujur."""
    data = json.loads(Path(path).read_text(encoding="utf-8"))
    olat, olon = data["origin"]

    def ll(p):
        lat, lon = unproject(p[0], p[1], olat, olon)
        return (round(lat, 7), round(lon, 7))

    feats = {"roads": [], "buildings": [], "places": [], "landcover": []}
    for r in data.get("roads", []):
        tags = {"highway": r["type"]}
        for key in ("access", "foot", "motor_vehicle", "oneway", "name"):
            if r.get(key):
                tags[key] = r[key]
        feats["roads"].append(road_record(r["id"], tags, [ll(p) for p in r["points"]]))
    mapping = {
        "roof_shape": "roof:shape", "roof_direction": "roof:direction",
        "roof_orientation": "roof:orientation", "roof_color": "roof:colour",
        "roof_material": "roof:material", "color": "building:colour",
        "material": "building:material", "facade_material": "building:facade:material",
        "name": "name",
    }
    for b in data.get("buildings", []):
        tags = {"building": b["type"]}
        if b.get("part"):
            tags["building:part"] = "yes"
        if b.get("height_source") == "height":
            tags["height"] = str(b["height"])
        elif b.get("height_source") == "levels" and b.get("levels"):
            tags["building:levels"] = str(b["levels"])
        if b.get("levels") and "building:levels" not in tags:
            tags["building:levels"] = str(b["levels"])
        for key, tag in mapping.items():
            if b.get(key):
                tags[tag] = b[key]
        for key, tag in (("min_height", "min_height"), ("min_level", "building:min_level"), ("roof_height", "roof:height")):
            if b.get(key):
                tags[tag] = str(b[key])
        feats["buildings"].append(building_record(b["id"], tags, [ll(p) for p in b["points"]]))
    for p in data.get("places", []):
        tags = {"name": p.get("name", ""), "brand": p.get("brand", "")}
        tags.update({"amenity": "fuel"} if p["kind"] == "fuel" else {"shop": "convenience"})
        place = place_record(p["id"], tags, ll(p["position"]))
        if place:
            feats["places"].append(place)
    return feats, {"ways_missing_nodes": 0, "relations_skipped": 0}


# ---------------------------------------------------------------- Overpass

_last_request = [0.0]


def overpass_query(bbox):
    w, s, e, n = bbox
    box = "({0},{1},{2},{3})".format(s, w, n, e)
    parts = [
        'way["highway"]' + box,
        'way["building"]' + box,
        'way["building:part"]' + box,
        'node["amenity"]' + box, 'way["amenity"]' + box,
        'node["shop"]' + box, 'way["shop"]' + box,
        'node["office"="government"]' + box, 'way["office"="government"]' + box,
        'node["highway"="bus_stop"]' + box,
        'node["public_transport"~"^(station|platform)$"]' + box,
        'node["railway"~"^(station|halt|tram_stop)$"]' + box,
        'way["railway"~"^(station|halt|tram_stop)$"]' + box,
        'way["landuse"~"^(farmland|orchard|vineyard|plantation|forest|meadow|grass|village_green|recreation_ground|paddy)$"]' + box,
        'way["natural"~"^(wood|scrub|grassland|wetland)$"]' + box,
        'way["leisure"~"^(park|garden)$"]' + box,
    ]
    return "[out:xml][timeout:120];\n(\n  " + ";\n  ".join(parts) + ";\n);\n(._;>;);\nout body;\n"


def tile_bboxes(bbox, tile_deg):
    west, south, east, north = bbox
    tiles = []
    lat = south
    while lat < north - 1e-12:
        lat2 = min(lat + tile_deg, north)
        lon = west
        while lon < east - 1e-12:
            lon2 = min(lon + tile_deg, east)
            tiles.append((round(lon, 7), round(lat, 7), round(lon2, 7), round(lat2, 7)))
            lon = lon2
        lat = lat2
    return tiles


def fetch_overpass(query, cache_dir, endpoint, delay, retries=4):
    cache_dir = Path(cache_dir)
    cache_dir.mkdir(parents=True, exist_ok=True)
    cached = cache_dir / ("overpass_" + hashlib.sha256(query.encode("utf-8")).hexdigest()[:20] + ".osm")
    if cached.exists():
        return cached.read_bytes()
    wait = delay - (time.time() - _last_request[0])
    if wait > 0 and _last_request[0] > 0:
        time.sleep(wait)
    body = urllib.parse.urlencode({"data": query}).encode("utf-8")
    last_error = None
    for attempt in range(1, retries + 1):
        request = urllib.request.Request(endpoint, data=body, headers={"User-Agent": USER_AGENT})
        try:
            _last_request[0] = time.time()
            with urllib.request.urlopen(request, timeout=180) as response:
                data = response.read()
            cached.write_bytes(data)
            return data
        except urllib.error.HTTPError as error:
            last_error = error
            if error.code not in (429, 502, 503, 504):
                break
            retry_after = error.headers.get("Retry-After") if error.headers else None
            time.sleep(int(retry_after) if retry_after and retry_after.isdigit() else 30 * attempt)
        except (urllib.error.URLError, TimeoutError) as error:
            last_error = error
            time.sleep(30 * attempt)
    raise RuntimeError("Overpass gagal: " + str(last_error))


def area_km2(bbox):
    w, s, e, n = bbox
    return (e - w) * M_PER_DEG_LON * math.cos(math.radians((s + n) / 2.0)) * (n - s) * M_PER_DEG_LAT / 1e6


# ---------------------------------------------------------------- chunk

def project_feature(feature, key, shared=None):
    lat0, lon0 = chunk_origin(*key)
    out = {k: v for k, v in feature.items() if k != "_geom"}
    geom = feature["_geom"]
    if isinstance(geom, tuple):
        out["position"] = project(geom[0], geom[1], lat0, lon0)
    else:
        out["points"] = [project(p[0], p[1], lat0, lon0) for p in geom]
    if shared is not None:
        out["shared"] = shared
    return out


def bucket_features(feats):
    chunks = {}

    def get(key):
        return chunks.setdefault(key, {"roads": [], "buildings": [], "places": [], "landcover": []})

    for road in feats["roads"]:
        keys = sorted(densify_chunks(road["_geom"]))
        for key in keys:
            get(key)["roads"].append(project_feature(road, key, shared=len(keys) > 1))
    for land in feats["landcover"]:
        keys = sorted(bbox_chunks(land["_geom"]))
        for key in keys:
            get(key)["landcover"].append(project_feature(land, key, shared=len(keys) > 1))
    for building in feats["buildings"]:
        key = chunk_of(*centroid(building["_geom"]))
        get(key)["buildings"].append(project_feature(building, key))
    for place in feats["places"]:
        key = chunk_of(*place["_geom"])
        get(key)["places"].append(project_feature(place, key))
    return chunks


def dumps(obj):
    return json.dumps(obj, ensure_ascii=False, sort_keys=True, separators=(",", ":")) + "\n"


def write_package(feats, stats, output, input_kind, bbox, extra_note=""):
    output = Path(output)
    chunk_dir = output / "chunks"
    chunk_dir.mkdir(parents=True, exist_ok=True)
    for old in chunk_dir.glob("*.json"):
        if re.match(r"^-?\d+_-?\d+\.json$", old.name):
            old.unlink()
    chunks = bucket_features(feats)
    entries = []
    for (cx, cy) in sorted(chunks):
        content = chunks[(cx, cy)]
        for name in content:
            content[name].sort(key=lambda r: id_key(r["id"]))
        lat0, lon0 = chunk_origin(cx, cy)
        doc = {
            "schema": SCHEMA_VERSION,
            "chunk": {"x": cx, "y": cy},
            "origin": [lat0, lon0],
            "bounds": chunk_bounds(cx, cy),
            "roads": content["roads"],
            "buildings": content["buildings"],
            "places": content["places"],
            "landcover": content["landcover"],
        }
        text = dumps(doc)
        filename = "{0}_{1}.json".format(cx, cy)
        (chunk_dir / filename).write_text(text, encoding="utf-8")
        entries.append({
            "x": cx, "y": cy, "file": "chunks/" + filename,
            "bytes": len(text.encode("utf-8")),
            "counts": {name: len(content[name]) for name in ("roads", "buildings", "places", "landcover")},
        })
    index = {
        "schema": SCHEMA_VERSION,
        "source": "OpenStreetMap",
        "license": LICENSE,
        "attribution": ATTRIBUTION,
        "input": input_kind,
        "note": extra_note,
        "bbox": list(bbox) if bbox else None,
        "grid": {
            "origin_lat": GRID_ORIGIN_LAT,
            "origin_lon": GRID_ORIGIN_LON,
            "step_deg": GRID_STEP_DEG,
            "nominal_size_m": 500,
            "chunk_id": "x=floor((lon-origin_lon)/step_deg), y=floor((lat-origin_lat)/step_deg)",
            "projection": "equirectangular lokal per chunk, titik asal = pusat chunk",
            "axes": "x ke timur, z ke selatan (utara = -z), meter",
            "m_per_deg_lat": M_PER_DEG_LAT,
            "m_per_deg_lon_at_equator": M_PER_DEG_LON,
        },
        "chunks": entries,
    }
    (output / "index.json").write_text(dumps(index), encoding="utf-8")
    report = quality_report(feats, stats, entries)
    (output / "quality_report.json").write_text(dumps(report), encoding="utf-8")
    return index, report


# ---------------------------------------------------------------- kualitas

def count_by(items, key):
    counts = {}
    for item in items:
        counts[item[key]] = counts.get(item[key], 0) + 1
    return {k: counts[k] for k in sorted(counts)}


def road_components(roads):
    parent = list(range(len(roads)))

    def find(i):
        while parent[i] != i:
            parent[i] = parent[parent[i]]
            i = parent[i]
        return i

    owner = {}
    for i, road in enumerate(roads):
        for p in road["_geom"]:
            key = (round(p[0], 7), round(p[1], 7))
            if key in owner:
                a, b = find(owner[key]), find(i)
                if a != b:
                    parent[a] = b
            else:
                owner[key] = i
    groups = {}
    for i in range(len(roads)):
        groups.setdefault(find(i), []).append(i)
    return sorted(groups.values(), key=lambda g: (-len(g), g[0]))


def quality_report(feats, stats, entries):
    roads, buildings = feats["roads"], feats["buildings"]
    anomalies = []
    for b in buildings:
        area = polygon_area_m2(b["_geom"])
        if area < 4.0:
            anomalies.append({"id": b["id"], "issue": "bangunan_luas_kurang_4m2", "value": round(area, 1)})
        elif area > 50000.0:
            anomalies.append({"id": b["id"], "issue": "bangunan_luas_lebih_50000m2", "value": round(area, 1)})
        if b["height"] >= 120.0:
            anomalies.append({"id": b["id"], "issue": "tinggi_dibatasi_120m", "value": b["height"]})
    for r in roads:
        length = polyline_length_m(r["_geom"])
        if length < 1.0:
            anomalies.append({"id": r["id"], "issue": "jalan_lebih_pendek_1m", "value": round(length, 2)})
    anomalies.sort(key=lambda a: (a["issue"], id_key(a["id"])))

    components = road_components(roads) if roads else []
    isolated = [roads[g[0]]["id"] for g in components if len(g) == 1]
    motor = [r for r in roads if r["class"] in MOTOR_CLASSES]
    sizes = [e["bytes"] for e in entries]
    return {
        "schema": SCHEMA_VERSION,
        "totals": {name: len(feats[name]) for name in ("roads", "buildings", "places", "landcover")},
        "chunks": {
            "count": len(entries),
            "bytes_total": sum(sizes),
            "bytes_max": max(sizes) if sizes else 0,
        },
        "by_category": {
            "roads_by_class": count_by(roads, "class"),
            "buildings_by_function": count_by(buildings, "function"),
            "places_by_kind": count_by(feats["places"], "kind"),
            "landcover_by_kind": count_by(feats["landcover"], "kind"),
        },
        "places_missing_required_kinds": [k for k in REQUIRED_PLACE_KINDS if not any(p["kind"] == k for p in feats["places"])],
        "estimated_values": {
            "buildings_height_estimated": sum(1 for b in buildings if b["height_source"] == "estimated"),
            "roads_width_estimated": sum(1 for r in roads if r["width_source"] == "estimated"),
            "roads_speed_estimated": sum(1 for r in roads if r["speed_source"] == "estimated"),
            "motor_roads_without_lanes": sum(1 for r in motor if r["lanes"] is None),
            "roads_without_name": sum(1 for r in roads if not r["name"]),
        },
        "connectivity": {
            "road_components": len(components),
            "roads_outside_largest_component": sum(len(g) for g in components[1:]),
            "isolated_roads": len(isolated),
            "isolated_road_ids": sorted(isolated, key=id_key)[:50],
            "note": "Jalan di tepi area bisa tampak terputus karena terpotong batas bbox.",
        },
        "input_problems": {
            "ways_missing_nodes": stats["ways_missing_nodes"],
            "relations_skipped": stats["relations_skipped"],
            "note": "Relasi (multipolygon) belum didukung dan dilewati.",
        },
        "anomalies_total": len(anomalies),
        "anomalies": anomalies[:100],
    }


def print_summary(index, report):
    t = report["totals"]
    print("Chunk: {0} ({1} KB total, terbesar {2} KB)".format(
        report["chunks"]["count"], report["chunks"]["bytes_total"] // 1024, report["chunks"]["bytes_max"] // 1024))
    print("Fitur unik: {0} jalan, {1} bangunan, {2} tempat, {3} lahan".format(
        t["roads"], t["buildings"], t["places"], t["landcover"]))
    e = report["estimated_values"]
    print("Perkiraan: {0} tinggi bangunan, {1} lebar jalan, {2} kecepatan".format(
        e["buildings_height_estimated"], e["roads_width_estimated"], e["roads_speed_estimated"]))
    c = report["connectivity"]
    print("Jalan: {0} komponen, {1} terisolasi".format(c["road_components"], c["isolated_roads"]))
    print("Anomali: {0}; kategori tempat belum ada: {1}".format(
        report["anomalies_total"], ", ".join(report["places_missing_required_kinds"]) or "-"))


# ---------------------------------------------------------------- CLI

def parse_bbox(text):
    values = tuple(float(v) for v in text.split(","))
    if len(values) != 4 or values[0] >= values[2] or values[1] >= values[3]:
        raise ValueError("bbox harus barat,selatan,timur,utara dengan nilai naik")
    if not (-180 <= values[0] <= 180 and -180 <= values[2] <= 180 and -90 <= values[1] <= 90 and -90 <= values[3] <= 90):
        raise ValueError("bbox di luar rentang koordinat")
    return values


def main(argv=None):
    parser = argparse.ArgumentParser(description="Bangun paket chunk peta dari OSM.")
    source = parser.add_mutually_exclusive_group()
    source.add_argument("--bbox", help="barat,selatan,timur,utara (derajat); unduh via Overpass")
    source.add_argument("--osm-file", help="berkas OSM XML lokal")
    source.add_argument("--legacy-json", help="snapshot lama central_jakarta_map.json")
    parser.add_argument("--output", default="godot/data/chunks")
    parser.add_argument("--cache-dir", default="tools/.cache/overpass")
    parser.add_argument("--endpoint", default=DEFAULT_ENDPOINT)
    parser.add_argument("--delay", type=float, default=10.0, help="jeda detik antar permintaan Overpass")
    parser.add_argument("--tile-deg", type=float, default=DEFAULT_TILE_DEG)
    parser.add_argument("--max-area-km2", type=float, default=MAX_AREA_KM2)
    args = parser.parse_args(argv)

    try:
        bbox = None
        if args.osm_file:
            store = new_store()
            parse_osm_into(Path(args.osm_file).read_bytes(), store)
            feats, stats = extract_features(store)
            input_kind, note = "osm-file", ""
        elif args.legacy_json:
            feats, stats = load_legacy(args.legacy_json)
            input_kind = "legacy-json"
            note = "Dikonversi dari snapshot lama: lajur, lebar, kecepatan, tempat selain SPBU/toko belum tersedia."
        else:
            bbox = parse_bbox(args.bbox) if args.bbox else PILOT_BBOX
            if area_km2(bbox) > args.max_area_km2:
                print("Area {0:.1f} km2 melebihi batas {1} km2 (--max-area-km2).".format(
                    area_km2(bbox), args.max_area_km2), file=sys.stderr)
                return 2
            store = new_store()
            tiles = tile_bboxes(bbox, args.tile_deg)
            for i, tile in enumerate(tiles, 1):
                print("Tile {0}/{1} {2}".format(i, len(tiles), tile), file=sys.stderr)
                parse_osm_into(fetch_overpass(overpass_query(tile), args.cache_dir, args.endpoint, args.delay), store)
            feats, stats = extract_features(store)
            input_kind, note = "overpass", ""
        for name in feats:
            feats[name].sort(key=lambda r: id_key(r["id"]))
        index, report = write_package(feats, stats, args.output, input_kind, bbox, note)
    except (OSError, ValueError, ET.ParseError, RuntimeError, KeyError) as error:
        print("Gagal: " + str(error), file=sys.stderr)
        return 1
    print_summary(index, report)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
