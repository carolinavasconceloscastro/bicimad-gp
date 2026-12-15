"""Assign every BiciMAD station to a Madrid district for the yearly Wrapped.

Inputs (downloaded by hand, not committed):
  * Neighbourhood (barrio) polygons in WGS84 GeoJSON, one feature per barrio
    with a ``name`` property. Derived from the Ayuntamiento de Madrid open data
    ("Barrios municipales de Madrid", datos.madrid.es).
  * District polygons in WGS84 GeoJSON with ``COD_DIS`` and ``NOMBRE``
    properties ("Distritos municipales de Madrid", datos.madrid.es).

Each station is placed in the barrio that contains it (nearest barrio when it
falls just outside every polygon), and the barrio gives the district. Barrios
are more detailed than the simplified district outlines, so they decide edge
cases. Stations outside every district polygon are outside the municipality
(BiciMAD's Pozuelo de Alarcón stations) and get their own zone.

Outputs:
  * assets/data/station_districts.json  (used on the device)
  * supabase/migrations/<stamp>_wrapped_station_districts.sql (server seed)
"""

from __future__ import annotations

import argparse
import json
import math
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
CATALOG = ROOT / "assets" / "data" / "station_catalog_snapshot.json"
ASSET = ROOT / "assets" / "data" / "station_districts.json"

OUTSIDE_CODE = "PZ"
OUTSIDE_NAME = "Pozuelo de Alarcón"

# Official district names (Ayuntamiento de Madrid).
DISTRICT_NAMES = {
    "01": "Centro",
    "02": "Arganzuela",
    "03": "Retiro",
    "04": "Salamanca",
    "05": "Chamartín",
    "06": "Tetuán",
    "07": "Chamberí",
    "08": "Fuencarral-El Pardo",
    "09": "Moncloa-Aravaca",
    "10": "Latina",
    "11": "Carabanchel",
    "12": "Usera",
    "13": "Puente de Vallecas",
    "14": "Moratalaz",
    "15": "Ciudad Lineal",
    "16": "Hortaleza",
    "17": "Villaverde",
    "18": "Villa de Vallecas",
    "19": "Vicálvaro",
    "20": "San Blas-Canillejas",
    "21": "Barajas",
    OUTSIDE_CODE: OUTSIDE_NAME,
}

# Barrios whose centroid falls in a neighbouring simplified district outline.
BARRIO_DISTRICT_OVERRIDES = {
    "Atocha": "02",
    "San Fermín": "12",
}


def canonical_code(station: dict) -> str:
    """Same canonical code as tools/station_elevation (name prefix wins)."""
    match = re.match(r"^\s*0*(\d+)\s*([a-z]?)\s*-", str(station["name"]), re.IGNORECASE)
    if not match:
        match = re.fullmatch(r"0*(\d+)\s*([a-z]?)", str(station["public_code"]).strip().lower())
    if not match:
        raise ValueError(f"Station has no canonical public code: {station!r}")
    return f"{int(match.group(1))}{match.group(2).lower()}"


def _polygons(geometry: dict) -> list:
    if geometry["type"] == "Polygon":
        return [geometry["coordinates"]]
    return geometry["coordinates"]


def _point_in_polygon(x: float, y: float, polygon: list) -> bool:
    inside = False
    for ring in polygon:
        count = len(ring)
        for index in range(count):
            x1, y1 = ring[index][:2]
            x2, y2 = ring[(index + 1) % count][:2]
            if (y1 > y) != (y2 > y) and x < (x2 - x1) * (y - y1) / (y2 - y1) + x1:
                inside = not inside
    return inside


def _contains(feature: dict, x: float, y: float) -> bool:
    return any(_point_in_polygon(x, y, p) for p in _polygons(feature["geometry"]))


def _distance(feature: dict, x: float, y: float) -> float:
    scale = math.cos(math.radians(40.4))
    return min(
        math.hypot((point[0] - x) * scale, point[1] - y)
        for polygon in _polygons(feature["geometry"])
        for ring in polygon
        for point in ring
    )


def _centroid(feature: dict) -> tuple[float, float]:
    points = [p for polygon in _polygons(feature["geometry"]) for p in polygon[0]]
    return (
        sum(p[0] for p in points) / len(points),
        sum(p[1] for p in points) / len(points),
    )


def build(barrios: list, districts: list, stations: list) -> list[dict]:
    barrio_district: dict[str, str] = {}
    for barrio in barrios:
        name = barrio["properties"]["name"]
        if name in BARRIO_DISTRICT_OVERRIDES:
            barrio_district[name] = BARRIO_DISTRICT_OVERRIDES[name]
            continue
        x, y = _centroid(barrio)
        hits = [d for d in districts if _contains(d, x, y)]
        district = hits[0] if hits else min(districts, key=lambda d: _distance(d, x, y))
        barrio_district[name] = str(district["properties"]["COD_DIS"]).zfill(2)

    rows = []
    for station in stations:
        x, y = station["longitude"], station["latitude"]
        if not any(_contains(d, x, y) for d in districts):
            code = OUTSIDE_CODE
        else:
            hits = [b for b in barrios if _contains(b, x, y)]
            barrio = hits[0] if hits else min(barrios, key=lambda b: _distance(b, x, y))
            code = barrio_district[barrio["properties"]["name"]]
        rows.append(
            {
                "canonical_code": canonical_code(station),
                "station_id": station["id"],
                "district_code": code,
            }
        )
    codes = [r["canonical_code"] for r in rows]
    duplicates = {c for c in codes if codes.count(c) > 1}
    if duplicates:
        raise ValueError(f"Duplicate canonical station codes: {sorted(duplicates)}")
    rows.sort(key=lambda r: (int(re.sub(r"[a-z]", "", r["canonical_code"])), r["canonical_code"]))
    return rows


def _sql_literal(value: str) -> str:
    return "'" + value.replace("'", "''") + "'"


def write_migration(rows: list[dict], path: Path) -> None:
    lines = [
        "-- Station to district lookup for the yearly Wrapped.",
        "-- Generated by tools/station_districts/build_station_districts.py from",
        "-- Ayuntamiento de Madrid open data (barrios and distritos municipales).",
        "create table if not exists public.bicimad_station_districts (",
        "  canonical_code text primary key,",
        "  station_id text not null unique,",
        "  district_code text not null,",
        "  district_name text not null,",
        "  updated_at timestamptz not null default now(),",
        "  constraint bicimad_station_districts_code_format",
        "    check (canonical_code ~ '^[0-9]+[a-z]?$')",
        ");",
        "",
        "alter table public.bicimad_station_districts enable row level security;",
        "revoke all on table public.bicimad_station_districts",
        "  from public, anon, authenticated;",
        "",
        "insert into public.bicimad_station_districts (",
        "  canonical_code, station_id, district_code, district_name",
        ") values",
    ]
    values = [
        "  ({}, {}, {}, {})".format(
            _sql_literal(r["canonical_code"]),
            _sql_literal(r["station_id"]),
            _sql_literal(r["district_code"]),
            _sql_literal(DISTRICT_NAMES[r["district_code"]]),
        )
        for r in rows
    ]
    lines.append(",\n".join(values))
    lines += [
        "on conflict (canonical_code) do update set",
        "  station_id = excluded.station_id,",
        "  district_code = excluded.district_code,",
        "  district_name = excluded.district_name,",
        "  updated_at = now();",
        "",
    ]
    path.write_text("\n".join(lines), encoding="utf-8")


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("barrios_geojson", type=Path)
    parser.add_argument("districts_geojson", type=Path)
    parser.add_argument("--migration", type=Path, required=True)
    args = parser.parse_args()

    barrios = json.loads(args.barrios_geojson.read_text(encoding="utf-8"))["features"]
    districts = json.loads(args.districts_geojson.read_text(encoding="utf-8"))["features"]
    stations = json.loads(CATALOG.read_text(encoding="utf-8"))["stations"]
    rows = build(barrios, districts, stations)

    asset = {
        "source": "Ayuntamiento de Madrid, datos abiertos (barrios y distritos municipales)",
        "districts": {code: name for code, name in DISTRICT_NAMES.items()},
        "stations": {r["station_id"]: r["district_code"] for r in rows},
    }
    ASSET.write_text(json.dumps(asset, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
    write_migration(rows, args.migration)


if __name__ == "__main__":
    main()
