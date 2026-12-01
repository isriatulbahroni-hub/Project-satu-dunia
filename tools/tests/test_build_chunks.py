"""Uji pipeline chunk (G1-A2). Jalankan: python3 -m unittest discover -s tools/tests -v"""
import json
import math
import sys
import tempfile
import unittest
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
import build_chunks as bc  # noqa: E402

SAMPLE = HERE / "data" / "sample.osm"
LEGACY = HERE.parent.parent / "godot" / "data" / "central_jakarta_map.json"


def load_package(out):
    out = Path(out)
    index = json.loads((out / "index.json").read_text(encoding="utf-8"))
    chunks = {}
    for entry in index["chunks"]:
        chunks[(entry["x"], entry["y"])] = json.loads((out / entry["file"]).read_text(encoding="utf-8"))
    report = json.loads((out / "quality_report.json").read_text(encoding="utf-8"))
    return index, chunks, report


def all_features(chunks, name):
    found = {}
    for key, doc in chunks.items():
        for feature in doc[name]:
            found.setdefault(feature["id"], []).append((key, feature))
    return found


class BuildChunksTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.tmp = tempfile.TemporaryDirectory()
        cls.out = Path(cls.tmp.name) / "paket"
        assert bc.main(["--osm-file", str(SAMPLE), "--output", str(cls.out)]) == 0
        cls.index, cls.chunks, cls.report = load_package(cls.out)

    @classmethod
    def tearDownClass(cls):
        cls.tmp.cleanup()

    def test_index_dan_grid(self):
        self.assertEqual(self.index["schema"], 1)
        self.assertEqual(self.index["grid"]["step_deg"], bc.GRID_STEP_DEG)
        self.assertIn("ODbL", self.index["license"])
        keys = [(c["x"], c["y"]) for c in self.index["chunks"]]
        self.assertEqual(keys, sorted(keys))
        self.assertEqual(len(keys), len(self.chunks))

    def test_id_chunk_stabil(self):
        # Titik yang sama selalu masuk chunk yang sama, berapa pun area yang diproses.
        self.assertEqual(bc.chunk_of(-6.187, 106.8235), (2849, 1291))
        self.assertEqual(bc.chunk_of(-6.187, 106.8265), (2850, 1291))

    def test_proyeksi_bolak_balik(self):
        lat0, lon0 = bc.chunk_origin(2849, 1291)
        x, z = bc.project(-6.1871, 106.8238, lat0, lon0)
        lat, lon = bc.unproject(x, z, lat0, lon0)
        self.assertAlmostEqual(lat, -6.1871, places=6)
        self.assertAlmostEqual(lon, 106.8238, places=6)

    def test_jalan_lintas_chunk(self):
        roads = all_features(self.chunks, "roads")
        for road_id, expected_chunks in (("way/1001", {(2849, 1291), (2850, 1291)}),
                                         ("way/1002", {(2850, 1291), (2850, 1292)})):
            found = roads[road_id]
            self.assertEqual({k for k, _ in found}, expected_chunks)
            for key, road in found:
                self.assertTrue(road["shared"])
                lat0, lon0 = bc.chunk_origin(*key)
                lat, lon = bc.unproject(*road["points"][0], lat0, lon0)
                self.assertAlmostEqual(lat, -6.1870, places=5)  # titik pertama kedua jalan = simpul 2

    def test_atribut_jalan(self):
        roads = all_features(self.chunks, "roads")
        a = roads["way/1001"][0][1]
        self.assertEqual((a["class"], a["lanes"], a["speed_kmh"], a["speed_source"], a["oneway"]),
                         ("primary", 4, 50, "tag", "yes"))
        self.assertEqual((a["width"], a["width_source"]), (12.0, "lanes"))
        b = roads["way/1002"][0][1]
        self.assertEqual((b["lanes"], b["width_source"], b["speed_source"], b["oneway"]),
                         (None, "estimated", "estimated", "no"))
        c = roads["way/1003"][0][1]
        self.assertEqual(c["speed_kmh"], 48)  # 30 mph

    def test_kategori_tempat_wajib(self):
        kinds = {f[0][1]["kind"] for f in all_features(self.chunks, "places").values()}
        for kind in bc.REQUIRED_PLACE_KINDS:
            self.assertIn(kind, kinds)
        self.assertEqual(self.report["places_missing_required_kinds"], [])

    def test_tutupan_lahan(self):
        land = all_features(self.chunks, "landcover")
        paddy = land["way/3001"]
        self.assertGreaterEqual(len(paddy), 2)
        self.assertTrue(all(f["kind"] == "paddy" and f["shared"] for _, f in paddy))
        self.assertEqual(land["way/3002"][0][1]["kind"], "park")

    def test_filter_privasi(self):
        text = "".join(p.read_text(encoding="utf-8") for p in self.out.rglob("*.json"))
        for secret in ("Rumah Pak Budi", "Budi", "Santoso", "812 3456", "021-5550100", "0812-0000-1111", "housenumber"):
            self.assertNotIn(secret, text)
        buildings = all_features(self.chunks, "buildings")
        self.assertEqual(buildings["way/2001"][0][1]["name"], "")
        self.assertEqual(buildings["way/2002"][0][1]["name"], "Gedung Niaga")
        self.assertEqual(buildings["way/2004"][0][1]["name"], "RS Contoh Sehat")
        # Nama usaha dipertahankan.
        self.assertIn("Warung Bu Siti", text)

    def test_alamat_tingkat_blok(self):
        place = all_features(self.chunks, "places")["node/31"][0][1]
        self.assertEqual(place["address"], {"street": "Jalan Contoh", "block": "Menteng"})

    def test_tinggi_bangunan(self):
        b = all_features(self.chunks, "buildings")
        self.assertEqual((b["way/2002"][0][1]["height"], b["way/2002"][0][1]["height_source"]), (45.0, "height"))
        self.assertEqual(b["way/2001"][0][1]["height_source"], "estimated")

    def test_laporan_kualitas(self):
        r = self.report
        self.assertEqual(r["totals"], {"roads": 4, "buildings": 4, "places": 14, "landcover": 2})
        self.assertEqual(r["estimated_values"]["buildings_height_estimated"], 3)
        self.assertEqual(r["input_problems"]["relations_skipped"], 1)
        self.assertEqual(r["input_problems"]["ways_missing_nodes"], 1)
        self.assertEqual(r["connectivity"]["isolated_road_ids"], ["way/1003", "way/1004"])
        self.assertTrue(any(a["id"] == "way/2003" for a in r["anomalies"]))

    def test_deterministik(self):
        with tempfile.TemporaryDirectory() as other:
            self.assertEqual(bc.main(["--osm-file", str(SAMPLE), "--output", other]), 0)
            files = sorted(p.relative_to(self.out) for p in self.out.rglob("*.json"))
            self.assertEqual(files, sorted(p.relative_to(other) for p in Path(other).rglob("*.json")))
            for f in files:
                self.assertEqual((self.out / f).read_bytes(), (Path(other) / f).read_bytes())

    def test_batas_area(self):
        self.assertEqual(bc.main(["--bbox", "100,-10,110,0", "--output", self.tmp.name]), 2)

    def test_parse_kecepatan(self):
        self.assertEqual(bc.parse_speed("50"), 50)
        self.assertEqual(bc.parse_speed("40 mph"), 64)
        self.assertIsNone(bc.parse_speed("none"))
        self.assertIsNone(bc.parse_speed(""))

    def test_tile_bbox_menutup_area(self):
        tiles = bc.tile_bboxes(bc.PILOT_BBOX, bc.DEFAULT_TILE_DEG)
        self.assertEqual(tiles[0][:2], (bc.PILOT_BBOX[0], bc.PILOT_BBOX[1]))
        self.assertEqual(tiles[-1][2:], (bc.PILOT_BBOX[2], bc.PILOT_BBOX[3]))
        self.assertLessEqual(bc.area_km2(bc.PILOT_BBOX), bc.MAX_AREA_KM2)


@unittest.skipUnless(LEGACY.exists(), "snapshot lama tidak ada")
class LegacyTest(unittest.TestCase):
    def test_konversi_snapshot_lama(self):
        legacy = json.loads(LEGACY.read_text(encoding="utf-8"))
        with tempfile.TemporaryDirectory() as out:
            self.assertEqual(bc.main(["--legacy-json", str(LEGACY), "--output", out]), 0)
            _, chunks, report = load_package(out)
        self.assertEqual(len(all_features(chunks, "roads")), len(legacy["roads"]))
        self.assertEqual(len(all_features(chunks, "buildings")), len(legacy["buildings"]))
        self.assertEqual(len(all_features(chunks, "places")), len(legacy["places"]))
        self.assertEqual(report["totals"]["buildings"], len(legacy["buildings"]))


if __name__ == "__main__":
    unittest.main()
