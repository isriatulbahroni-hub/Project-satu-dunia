import argparse
import json
import math
import re
import sys
import urllib.parse
import urllib.request
import xml.etree.ElementTree as ET
from pathlib import Path


DEFAULT_BBOX = (106.8175, -6.1925, 106.8285, -6.1815)
OSM_MAP_URL = "https://www.openstreetmap.org/api/0.6/map"


def parse_tags(element):
    return {tag.attrib["k"]: tag.attrib["v"] for tag in element.findall("tag")}


def local_point(lat, lon, origin_lat, origin_lon):
    x = (lon - origin_lon) * 111320.0 * math.cos(math.radians(origin_lat))
    z = -(lat - origin_lat) * 111132.0
    return [round(x, 2), round(z, 2)]


def way_points(way, nodes, origin_lat, origin_lon):
    points = []
    for ref in way.findall("nd"):
        point = nodes.get(ref.attrib["ref"])
        if point is None:
            return []
        points.append(local_point(point[0], point[1], origin_lat, origin_lon))
    return points


def building_height(tags):
    height = tags.get("height", "")
    match = re.match(r"\s*(\d+(?:\.\d+)?)", height)
    if match:
        return max(3.0, min(120.0, float(match.group(1))))

    levels = tags.get("building:levels", "")
    match = re.match(r"\s*(\d+(?:\.\d+)?)", levels)
    if match:
        return max(3.0, min(120.0, float(match.group(1)) * 3.0))

    if tags.get("building") in {"commercial", "office", "retail", "hotel"}:
        return 12.0
    return 7.5


def building_height_source(tags):
    if optional_number(tags.get("height", "")) > 0.0:
        return "height"
    if optional_number(tags.get("building:levels", "")) > 0.0:
        return "levels"
    return "estimated"


def optional_number(value):
    match = re.match(r"\s*(\d+(?:\.\d+)?)", value)
    return float(match.group(1)) if match else 0.0


def place_record(tags, point, osm_id):
    if tags.get("amenity") == "fuel":
        kind = "fuel"
    elif tags.get("shop") in {"convenience", "supermarket", "kiosk"}:
        kind = "shop"
    elif tags.get("brand", "").lower() in {"indomaret", "alfamart"}:
        kind = "shop"
    else:
        return None

    name = tags.get("name") or tags.get("brand") or tags.get("shop", "").title()
    return {
        "id": osm_id,
        "kind": kind,
        "name": name,
        "brand": tags.get("brand", ""),
        "position": point,
    }


def polygon_center(points):
    if len(points) < 3:
        return points[0] if points else [0.0, 0.0]
    open_points = points[:-1] if points[0] == points[-1] else points
    return [
        round(sum(point[0] for point in open_points) / len(open_points), 2),
        round(sum(point[1] for point in open_points) / len(open_points), 2),
    ]


def import_map(bbox):
    west, south, east, north = bbox
    origin_lat = (south + north) / 2.0
    origin_lon = (west + east) / 2.0
    query = urllib.parse.urlencode({"bbox": ",".join(str(value) for value in bbox)})
    request = urllib.request.Request(
        OSM_MAP_URL + "?" + query,
        headers={"User-Agent": "NusantaraSimulator/0.1 (OpenStreetMap import)"},
    )
    with urllib.request.urlopen(request, timeout=120) as response:
        root = ET.fromstring(response.read())

    nodes = {
        node.attrib["id"]: (float(node.attrib["lat"]), float(node.attrib["lon"]))
        for node in root.findall("node")
    }
    roads = []
    buildings = []
    places = []

    for node in root.findall("node"):
        tags = parse_tags(node)
        place = place_record(
            tags,
            local_point(float(node.attrib["lat"]), float(node.attrib["lon"]), origin_lat, origin_lon),
            "node/" + node.attrib["id"],
        )
        if place:
            places.append(place)

    for way in root.findall("way"):
        tags = parse_tags(way)
        points = way_points(way, nodes, origin_lat, origin_lon)
        osm_id = "way/" + way.attrib["id"]

        if tags.get("highway") and len(points) >= 2:
            roads.append(
                {
                    "id": osm_id,
                    "type": tags["highway"],
                    "access": tags.get("access", ""),
                    "foot": tags.get("foot", ""),
                    "vehicle": tags.get("vehicle", ""),
                    "motor_vehicle": tags.get("motor_vehicle", ""),
                    "oneway": tags.get("oneway", ""),
                    "name": tags.get("name", ""),
                    "points": points,
                }
            )

        building_type = tags.get("building") or tags.get("building:part", "")
        if building_type and building_type != "no" and len(points) >= 4:
            if points[0] == points[-1]:
                points = points[:-1]
            if len(points) >= 3:
                buildings.append(
                    {
                        "id": osm_id,
                        "type": building_type,
                        "height": building_height(tags),
                        "height_source": building_height_source(tags),
                        "levels": optional_number(tags.get("building:levels", "")),
                        "min_height": optional_number(tags.get("min_height", "")),
                        "min_level": optional_number(tags.get("building:min_level", "")),
                        "part": tags.get("building:part") == "yes",
                        "roof_shape": tags.get("roof:shape", ""),
                        "roof_height": optional_number(tags.get("roof:height", "")),
                        "roof_direction": tags.get("roof:direction", ""),
                        "roof_orientation": tags.get("roof:orientation", ""),
                        "roof_color": tags.get("roof:colour", tags.get("roof:color", "")),
                        "roof_material": tags.get("roof:material", ""),
                        "color": tags.get(
                            "building:colour",
                            tags.get("building:color", tags.get("colour", tags.get("color", ""))),
                        ),
                        "material": tags.get("building:material", tags.get("material", "")),
                        "facade_material": tags.get("building:facade:material", ""),
                        "name": tags.get("name", ""),
                        "points": points,
                    }
                )

        place = place_record(tags, polygon_center(points), osm_id)
        if place:
            places.append(place)

    return {
        "source": "OpenStreetMap",
        "license": "Open Database License (ODbL) 1.0",
        "attribution": "© OpenStreetMap contributors",
        "origin": [round(origin_lat, 7), round(origin_lon, 7)],
        "bounds": [west, south, east, north],
        "roads": roads,
        "buildings": buildings,
        "places": places,
    }


def main():
    parser = argparse.ArgumentParser(description="Download and normalize a small OSM map area.")
    parser.add_argument(
        "--bbox",
        default=",".join(str(value) for value in DEFAULT_BBOX),
        help="west,south,east,north in longitude/latitude degrees",
    )
    parser.add_argument(
        "--output",
        default="godot/data/central_jakarta_map.json",
        help="output JSON path",
    )
    args = parser.parse_args()

    try:
        bbox = tuple(float(value) for value in args.bbox.split(","))
        if len(bbox) != 4 or bbox[0] >= bbox[2] or bbox[1] >= bbox[3]:
            raise ValueError("bbox must be west,south,east,north with increasing bounds")
        data = import_map(bbox)
        output = Path(args.output)
        output.parent.mkdir(parents=True, exist_ok=True)
        output.write_text(json.dumps(data, ensure_ascii=False, separators=(",", ":")), encoding="utf-8")
    except (OSError, ValueError, ET.ParseError) as error:
        print("OSM import failed: " + str(error), file=sys.stderr)
        return 1

    print(
        "Imported {0} roads, {1} buildings and {2} places into {3}".format(
            len(data["roads"]), len(data["buildings"]), len(data["places"]), output
        )
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
