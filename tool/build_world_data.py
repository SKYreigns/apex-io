#!/usr/bin/env python3
"""
APEX.io Topology-Preserving Real-World Geography Pipeline
Source: Natural Earth 50m Admin 0 Countries (public domain, nvkelso/natural-earth-vector)

Produces assets/data/world_geo.json containing:
- Single authoritative shared-arc topology (TopoJSON-style quantized arcs)
- Smooth endpoints-pinned borders shared identically by neighboring countries
- ~196 recognized sovereign countries (UN 193 + Observers PSX/VAT + TWN/KOS)
- Antarctica stored separately as a non-conquest 7th continent record
- Real geodesic land area (km^2) for weighted continent unlock calculation
- Real shared-border + documented maritime adjacency graph
- Robinson-style global projection coordinates + local arena metadata
"""

import json
import math
import os
import sys
from collections import defaultdict

# Continent remapping for Natural Earth "Seven seas (open ocean)" & transcontinental accuracy
CONTINENT_OVERRIDES = {
    "MDV": "asia",       # Maldives
    "MUS": "africa",     # Mauritius
    "SYC": "africa",     # Seychelles
    "CPV": "africa",     # Cabo Verde
    "STP": "africa",     # Sao Tome and Principe
    "COM": "africa",     # Comoros
    "CYP": "europe",     # Cyprus (commonly grouped with Europe in UN/games; note NE has Asia)
    "RUS": "asia",       # Keep Russia consistent with NE (Europe or Asia)
    "TUR": "asia",
    "KAZ": "asia",
    "GEO": "europe",
    "ARM": "asia",
    "AZE": "asia",
}

# Sovereign recognition standard:
# - All TYPE == 'Sovereign country' (excluding non-UN breakaways CYN, SOL)
# - Core TYPE in {'Country', 'Sovereignty', 'Disputed', 'Indeterminate'} explicitly whitelisted:
EXPLICIT_INCLUDE = {
    "USA", "GBR", "NZL", "NLD", "FRA", "FIN", "DNK", "CHN", "AUS",
    "KAZ", "CUB", "ISR", "PSX", "KOS", "TWN", "VAT",
}
EXPLICIT_EXCLUDE = {
    "CYN",  # Northern Cyprus (non-UN breakaway; Cyprus CYP covers the island)
    "SOL",  # Somaliland (non-UN; Somalia SOM covers the territory)
    "KAS",  # Siachen Glacier (uninhabited disputed glacier)
    "SAH",  # Western Sahara (indeterminate non-sovereign)
    "ATA",  # Antarctica (handled separately as 7th non-conquest continent!)
}

# Clean short display names where Natural Earth ADMIN is verbose
DISPLAY_NAME_OVERRIDES = {
    "USA": "United States",
    "GBR": "United Kingdom",
    "RUS": "Russia",
    "COD": "DR Congo",
    "COG": "Republic of Congo",
    "TZA": "Tanzania",
    "KOR": "South Korea",
    "PRK": "North Korea",
    "VNM": "Vietnam",
    "IRN": "Iran",
    "SYR": "Syria",
    "LAO": "Laos",
    "MMR": "Myanmar",
    "BOL": "Bolivia",
    "VEN": "Venezuela",
    "CZE": "Czechia",
    "SVK": "Slovakia",
    "MKD": "North Macedonia",
    "BIH": "Bosnia & Herz.",
    "SWZ": "Eswatini",
    "CIV": "Côte d'Ivoire",
    "GNB": "Guinea-Bissau",
    "SSD": "South Sudan",
    "CAF": "Central African Rep.",
    "GNQ": "Equatorial Guinea",
    "STP": "São Tomé & Príncipe",
    "CPV": "Cabo Verde",
    "FSM": "Micronesia",
    "MHL": "Marshall Islands",
    "SLB": "Solomon Islands",
    "VCT": "St. Vincent",
    "KNA": "St. Kitts & Nevis",
    "LCA": "St. Lucia",
    "ATG": "Antigua & Barbuda",
    "TTO": "Trinidad & Tobago",
    "DOM": "Dominican Rep.",
    "BHS": "Bahamas",
    "ARE": "UAE",
    "BRN": "Brunei",
    "TLS": "Timor-Leste",
    "PSE": "Palestine",
    "PSX": "Palestine",
    "SRB": "Serbia",
    "VAT": "Vatican City",
}

# Stable ISO-A2 fallbacks where Natural Earth uses -99
ISO2_OVERRIDES = {
    "FRA": "FR",
    "NOR": "NO",
    "KOS": "XK",
    "TWN": "TW",
    "PSX": "PS",
    "SOM": "SO",
    "NAM": "NA",
}

# Documented maritime adjacency links so island nations & straits stay connected
MARITIME_NEIGHBORS = [
    ("GBR", "FRA"), ("GBR", "IRL"), ("GBR", "BEL"), ("GBR", "NLD"), ("GBR", "NOR"), ("GBR", "DNK"),
    ("IRL", "ISL"), ("ISL", "NOR"), ("ISL", "DNK"),
    ("DNK", "SWE"), ("DNK", "NOR"), ("SWE", "FIN"), ("FIN", "EST"),
    ("ITA", "MLT"), ("TUN", "MLT"), ("GRC", "CYP"), ("TUR", "CYP"), ("LBN", "CYP"),
    ("ESP", "MAR"), ("ITA", "TUN"), ("ITA", "ALB"), ("ITA", "GRC"),
    ("CUB", "USA"), ("CUB", "JAM"), ("CUB", "HTI"), ("CUB", "BHS"), ("CUB", "MEX"),
    ("BHS", "USA"), ("BHS", "HTI"),
    ("JAM", "HTI"), ("PRI", "DOM"), ("DMA", "LCA"), ("LCA", "VCT"), ("VCT", "GRD"),
    ("GRD", "TTO"), ("TTO", "VEN"), ("ATG", "KNA"), ("KNA", "DMA"), ("BRB", "LCA"), ("BRB", "VCT"),
    ("JPN", "KOR"), ("JPN", "RUS"), ("JPN", "CHN"), ("JPN", "TWN"),
    ("TWN", "CHN"), ("TWN", "PHL"),
    ("PHL", "MYS"), ("PHL", "IDN"), ("PHL", "BRN"),
    ("SGP", "MYS"), ("SGP", "IDN"),
    ("IND", "LKA"), ("IND", "MDV"), ("LKA", "MDV"),
    ("SAU", "BHR"), ("QAT", "BHR"), ("IRN", "BHR"),
    ("IRN", "OMN"), ("IRN", "ARE"), ("YEM", "DJI"), ("YEM", "SOM"),
    ("MDG", "MOZ"), ("MDG", "COM"), ("MDG", "MUS"), ("COM", "TZA"),
    ("SYC", "MDG"), ("SYC", "MUS"), ("SYC", "KEN"),
    ("CPV", "SEN"), ("STP", "GAB"), ("STP", "GNQ"),
    ("AUS", "NZL"), ("AUS", "PNG"), ("AUS", "IDN"), ("AUS", "TLS"),
    ("NZL", "FJI"), ("NZL", "TON"), ("CAN", "ISL"), ("CAN", "RUS"),
    ("PNG", "SLB"), ("SLB", "VUT"), ("VUT", "FJI"), ("FJI", "TON"), ("FJI", "WSM"),
    ("FJI", "TUV"), ("TUV", "KIR"), ("KIR", "MHL"), ("MHL", "FSM"), ("FSM", "PLW"),
    ("PLW", "PHL"), ("PLW", "IDN"), ("NRU", "KIR"), ("NRU", "SLB"), ("WSM", "TON"),
    ("MCO", "FRA"), ("MCO", "ITA"), ("SMR", "ITA"), ("VAT", "ITA"),
    ("AND", "FRA"), ("AND", "ESP"), ("LIE", "AUT"), ("LIE", "CHE"),
    ("RUS", "USA"), ("GRD", "BRB"), ("ATG", "LCA"), ("BLZ", "CUB"),
]

# Robinson projection table (standard lat -> plen, pdfe)
ROBINSON_TABLE = [
    (0, 1.0000, 0.0000), (5, 0.9986, 0.0620), (10, 0.9954, 0.1240),
    (15, 0.9900, 0.1860), (20, 0.9822, 0.2480), (25, 0.9730, 0.3100),
    (30, 0.9600, 0.3720), (35, 0.9427, 0.4340), (40, 0.9216, 0.4958),
    (45, 0.8962, 0.5571), (50, 0.8679, 0.6176), (55, 0.8350, 0.6769),
    (60, 0.7986, 0.7346), (65, 0.7597, 0.7903), (70, 0.7186, 0.8435),
    (75, 0.6732, 0.8936), (80, 0.6213, 0.9394), (85, 0.5722, 0.9761),
    (90, 0.5322, 1.0000),
]

def robinson_project(lon, lat):
    alat = min(90.0, max(0.0, abs(lat)))
    idx = min(len(ROBINSON_TABLE) - 2, int(alat // 5))
    l0, p0, y0 = ROBINSON_TABLE[idx]
    l1, p1, y1 = ROBINSON_TABLE[idx + 1]
    t = (alat - l0) / (l1 - l0)
    plen = p0 + (p1 - p0) * t
    pdfe = y0 + (y1 - y0) * t
    x = 0.5 + (lon / 360.0) * plen * 0.98
    y = 0.5 - (1 if lat >= 0 else -1) * pdfe * 0.48
    return x, y

def spherical_ring_area_km2(ring):
    """Approximate geodesic polygon area using spherical excess formula."""
    if len(ring) < 3:
        return 0.0
    R = 6371.0088
    total = 0.0
    n = len(ring)
    for i in range(n):
        lon1, lat1 = math.radians(ring[i][0]), math.radians(ring[i][1])
        lon2, lat2 = math.radians(ring[(i + 1) % n][0]), math.radians(ring[(i + 1) % n][1])
        total += (lon2 - lon1) * (2.0 + math.sin(lat1) + math.sin(lat2))
    return abs(total * R * R / 2.0)

def rdp(pts, eps):
    if len(pts) <= 2 or eps <= 0:
        return pts
    # Iterative Ramer-Douglas-Peucker to avoid recursion limits
    keep = [False] * len(pts)
    keep[0] = True
    keep[-1] = True
    stack = [(0, len(pts) - 1)]
    while stack:
        a, b = stack.pop()
        if b - a <= 1:
            continue
        x1, y1 = pts[a]
        x2, y2 = pts[b]
        dx, dy = x2 - x1, y2 - y1
        l2 = dx * dx + dy * dy
        max_d = -1.0
        idx = a
        for i in range(a + 1, b):
            px, py = pts[i]
            if l2 == 0:
                d = math.hypot(px - x1, py - y1)
            else:
                t = max(0.0, min(1.0, ((px - x1) * dx + (py - y1) * dy) / l2))
                d = math.hypot(px - (x1 + t * dx), py - (y1 + t * dy))
            if d > max_d:
                max_d = d
                idx = i
        if max_d > eps:
            keep[idx] = True
            stack.append((a, idx))
            stack.append((idx, b))
    return [pts[i] for i in range(len(pts)) if keep[i]]

def chaikin_open(pts):
    """One endpoint-pinned Chaikin pass so shared borders remain vertex-identical."""
    if len(pts) <= 2:
        return pts
    out = [pts[0]]
    for i in range(len(pts) - 1):
        ax, ay = pts[i]
        bx, by = pts[i + 1]
        if i > 0:
            out.append((ax * 0.75 + bx * 0.25, ay * 0.75 + by * 0.25))
        if i < len(pts) - 2:
            out.append((ax * 0.25 + bx * 0.75, ay * 0.25 + by * 0.75))
    out.append(pts[-1])
    return out

def norm_continent(raw):
    return {
        "North America": "north_america",
        "South America": "south_america",
        "Europe": "europe",
        "Africa": "africa",
        "Asia": "asia",
        "Oceania": "oceania",
        "Antarctica": "antarctica",
    }.get(raw, "asia")

def q_pt(lon, lat, scale=1000):
    return (round(lon * scale), round(lat * scale))

def main():
    raw_path = sys.argv[1] if len(sys.argv) > 1 else (
        "/home/antigravity/.gemini/jetski/brain/v1/default/jetski_remote_agents_3p_devbox/"
        "e7ae3bab-8a9b-4cbd-b382-898e1771554c/scratch/ne/ne_50m_admin_0_countries.geojson"
    )
    out_path = sys.argv[2] if len(sys.argv) > 2 else "assets/data/world_geo.json"

    data = json.load(open(raw_path, "r", encoding="utf-8"))
    features = data["features"]

    # Step 1: Select recognized sovereign country features + Antarctica separately
    selected = []
    antarctica_feat = None
    omitted = []

    for f in features:
        p = f["properties"]
        code = p.get("ADM0_A3") or p.get("ISO_A3")
        ftype = p.get("TYPE")
        if code == "ATA":
            antarctica_feat = f
            continue
        if code in EXPLICIT_EXCLUDE:
            omitted.append((code, p.get("ADMIN"), f"excluded_policy:{ftype}"))
            continue
        if ftype == "Sovereign country" or code in EXPLICIT_INCLUDE:
            selected.append(f)
        else:
            omitted.append((code, p.get("ADMIN"), f"non_sovereign:{ftype}"))

    # Ensure unique IDs
    seen_ids = set()
    countries_raw = []
    for f in selected:
        p = f["properties"]
        code = p.get("ADM0_A3")
        if code in seen_ids:
            continue
        seen_ids.add(code)
        countries_raw.append(f)

    print(f"Selected {len(countries_raw)} sovereign countries (+ Antarctica separately)")
    print(f"Omitted {len(omitted)} non-sovereign/excluded features")

    # Step 2: Build shared-arc topology from quantized boundary rings
    # Map directed edge (u, v) -> set of country codes that traverse it
    edge_owners = defaultdict(set)
    country_rings = {}  # code -> list of quantized closed rings (outer rings only per component)
    country_areas = {}
    country_meta = {}

    for f in countries_raw:
        p = f["properties"]
        code = p["ADM0_A3"]
        geom = f["geometry"]
        polys = [geom["coordinates"]] if geom["type"] == "Polygon" else geom["coordinates"]

        outer_rings_q = []
        total_area = 0.0
        for poly in polys:
            if not poly or not poly[0]:
                continue
            outer = poly[0]
            a_km2 = spherical_ring_area_km2(outer)
            # Subtract hole areas
            for hole in poly[1:]:
                a_km2 -= spherical_ring_area_km2(hole)
            total_area += max(0.0, a_km2)
            qr = []
            for pt in outer:
                q = q_pt(pt[0], pt[1])
                if not qr or qr[-1] != q:
                    qr.append(q)
            if len(qr) >= 4 and qr[0] == qr[-1]:
                outer_rings_q.append(qr)
            elif len(qr) >= 3:
                qr.append(qr[0])
                outer_rings_q.append(qr)

        # Sort components largest first
        ring_areas = []
        for qr in outer_rings_q:
            ra = spherical_ring_area_km2([(pt[0]/1000.0, pt[1]/1000.0) for pt in qr])
            ring_areas.append((ra, qr))
        ring_areas.sort(key=lambda x: -x[0])

        # Keep up to 12 largest components (or any >= 0.4% of country area) for crisp performance
        # while always keeping at least the primary landmass!
        kept_rings = []
        max_a = ring_areas[0][0] if ring_areas else 1.0
        for idx, (ra, qr) in enumerate(ring_areas):
            if idx == 0 or (idx < 12 and ra >= max_a * 0.004):
                kept_rings.append(qr)

        country_rings[code] = kept_rings
        country_areas[code] = max(0.5, round(total_area, 1))

        # Populate undirected edge -> owners
        for qr in kept_rings:
            for i in range(len(qr) - 1):
                a, b = qr[i], qr[i + 1]
                key = (a, b) if a < b else (b, a)
                edge_owners[key].add(code)

        raw_cont = p.get("CONTINENT")
        cont_id = CONTINENT_OVERRIDES.get(code, norm_continent(raw_cont))
        iso2 = p.get("ISO_A2")
        if not iso2 or iso2 == "-99" or len(iso2) != 2:
            iso2 = ISO2_OVERRIDES.get(code, code[:2])

        name = DISPLAY_NAME_OVERRIDES.get(code, p.get("NAME") or p.get("ADMIN"))
        country_meta[code] = {
            "id": code.lower(),
            "code": code,
            "iso2": iso2,
            "name": name,
            "continentId": cont_id,
            "areaKm2": country_areas[code],
        }

    # Build vertex -> set of adjacent edge owner tuples to identify junction vertices
    vert_sigs = defaultdict(set)
    for (a, b), owners in edge_owners.items():
        sig = tuple(sorted(owners))
        vert_sigs[a].add(sig)
        vert_sigs[b].add(sig)
    junctions = {v for v, sigs in vert_sigs.items() if len(sigs) > 1}

    # Step 3: Split rings into canonical arcs, smoothing each arc ONCE
    canonical_map = {}  # tuple(pts) -> arc_id
    arcs_raw = []       # list of list[(lon, lat)]
    arc_owners = []     # list of set(country_codes)
    country_arc_rings = {}

    def get_or_add_arc(seg, code):
        rev_seg = seg[::-1]
        ts = tuple(seg)
        tr = tuple(rev_seg)
        if ts in canonical_map:
            aid = canonical_map[ts]
            arc_owners[aid].add(code)
            return aid
        if tr in canonical_map:
            aid = canonical_map[tr]
            arc_owners[aid].add(code)
            return ~aid
        aid = len(arcs_raw)
        canonical_map[ts] = aid
        arcs_raw.append([(p[0] / 1000.0, p[1] / 1000.0) for p in seg])
        arc_owners.append({code})
        return aid

    for code, rings in country_rings.items():
        encoded_rings = []
        for qr in rings:
            pts = qr[:-1]  # open cycle
            if len(pts) < 3:
                continue
            j_indices = [i for i, v in enumerate(pts) if v in junctions]
            if not j_indices:
                # Closed island ring with no shared junctions
                seg = pts + [pts[0]]
                aid = get_or_add_arc(seg, code)
                encoded_rings.append([aid])
            else:
                start = j_indices[0]
                rotated = pts[start:] + pts[:start] + [pts[start]]
                ring_arcs = []
                cur_seg = [rotated[0]]
                for i in range(1, len(rotated)):
                    cur_seg.append(rotated[i])
                    if i == len(rotated) - 1 or rotated[i] in junctions:
                        if len(cur_seg) >= 2:
                            ring_arcs.append(get_or_add_arc(cur_seg, code))
                        cur_seg = [rotated[i]]
                if ring_arcs:
                    encoded_rings.append(ring_arcs)
        country_arc_rings[code] = encoded_rings

    # Derive exact land adjacency directly from shared arcs
    adj = defaultdict(set)
    for owners in arc_owners:
        if len(owners) >= 2:
            ol = list(owners)
            for i in range(len(ol)):
                for j in range(i + 1, len(ol)):
                    adj[ol[i]].add(ol[j])
                    adj[ol[j]].add(ol[i])

    # Add documented maritime links (symmetric)
    for a, b in MARITIME_NEIGHBORS:
        if a in country_meta and b in country_meta and a != b:
            adj[a].add(b)
            adj[b].add(a)

    # Simplify & smooth each unique arc ONCE (preserving shared endpoints identically!)
    arcs_world = []
    arcs_ll = []
    for aid, pts in enumerate(arcs_raw):
        owners = arc_owners[aid]
        min_area = min(country_areas[c] for c in owners)
        # Adaptive RDP tolerance: preserve tiny countries & islands crisply!
        if min_area < 2000:
            eps = 0.008
        elif min_area < 25000:
            eps = 0.05
        elif min_area < 200000:
            eps = 0.14
        elif min_area < 1200000:
            eps = 0.22
        else:
            eps = 0.34

        simp = rdp(pts, eps)
        # Avoid collapsing closed loops below 4 pts
        if pts[0] == pts[-1] and len(simp) < 5:
            simp = rdp(pts, eps * 0.25)
        if pts[0] == pts[-1] and len(simp) < 5:
            simp = pts
        # Smooth with endpoint-pinned Chaikin for clean illustrated borders
        smooth = chaikin_open(simp) if len(simp) >= 3 and len(simp) <= 85 else simp

        # Store world-projected quantized integer coords [0..10000, 0..5600]
        w_coords = []
        ll_coords = []
        for lon, lat in smooth:
            wx, wy = robinson_project(lon, lat)
            w_coords.append([round(wx * 10000), round(wy * 10000)])
            ll_coords.append([round(lon * 10000), round(lat * 10000)])
        arcs_world.append(w_coords)
        arcs_ll.append(ll_coords)

    # Process Antarctica separately (non-conquest 7th continent visual!)
    antarctica_rings_w = []
    if antarctica_feat is not None:
        geom = antarctica_feat["geometry"]
        polys = [geom["coordinates"]] if geom["type"] == "Polygon" else geom["coordinates"]
        ring_list = []
        for poly in polys:
            if not poly or not poly[0]:
                continue
            outer = poly[0]
            ra = spherical_ring_area_km2(outer)
            if ra > 50000:
                ring_list.append((ra, outer))
        ring_list.sort(key=lambda x: -x[0])
        for _, outer in ring_list[:3]:
            simp = rdp([(p[0], p[1]) for p in outer], 0.9)
            w_pts = []
            for lon, lat in simp:
                wx, wy = robinson_project(lon, lat)
                w_pts.append([round(wx * 10000), round(wy * 10000)])
            if len(w_pts) >= 4:
                antarctica_rings_w.append(w_pts)

    # Compute centroids & difficulty/size class + build output records
    def size_class(area_km2):
        if area_km2 < 5000:
            return "small", 2, 0.88
        if area_km2 < 80000:
            return "medium", 3, 0.94
        if area_km2 < 500000:
            return "large", 4, 1.00
        if area_km2 < 2500000:
            return "very_large", 5, 1.05
        return "massive", 6, 1.10

    countries_out = []
    for code in sorted(country_meta.keys()):
        meta = country_meta[code]
        rings = country_arc_rings[code]
        if not rings:
            continue
        # Primary component centroid (using first/largest ring)
        primary_pts = []
        for aid in rings[0]:
            pts = arcs_world[aid] if aid >= 0 else list(reversed(arcs_world[~aid]))
            primary_pts.extend(pts)
        cx = round(sum(p[0] for p in primary_pts) / len(primary_pts))
        cy = round(sum(p[1] for p in primary_pts) / len(primary_pts))

        sc, bots, speed = size_class(meta["areaKm2"])
        is_micro = meta["areaKm2"] < 4000
        reward_coins = {"small": 120, "medium": 160, "large": 210, "very_large": 270, "massive": 340}[sc]
        reward_xp = {"small": 50, "medium": 70, "large": 95, "very_large": 120, "massive": 150}[sc]

        countries_out.append({
            "id": meta["id"],
            "code": code,
            "iso2": meta["iso2"],
            "name": meta["name"],
            "continentId": meta["continentId"],
            "areaKm2": meta["areaKm2"],
            "sizeClass": sc,
            "isSmall": is_micro,
            "isIsland": len(adj[code]) == 0 or all(
                (a in MARITIME_NEIGHBORS or b in MARITIME_NEIGHBORS)
                for a, b in [(code, n) for n in adj[code]]
            ),
            "botCount": bots,
            "botSpeedMul": speed,
            "rewardCoins": reward_coins,
            "rewardXp": reward_xp,
            "cx": cx,
            "cy": cy,
            "rings": rings,
            "neighbors": sorted(n.lower() for n in adj[code]),
        })

    # Continent records (7-continent model; Antarctica separate non-conquest!)
    cont_defs = [
        ("north_america", "North America", 0, 75.0, True, "Raccoon", "skin", "raccoon", 600, 220),
        ("south_america", "South America", 1, 75.0, True, "Ember Trail", "trail", "ember", 600, 220),
        ("europe", "Europe", 2, 75.0, True, "Flow Arrows", "trail", "chevron", 650, 240),
        ("africa", "Africa", 3, 75.0, True, "Frost Trail", "trail", "frost", 700, 260),
        ("asia", "Asia", 4, 75.0, True, "Wave Trail", "trail", "wave", 800, 300),
        ("oceania", "Oceania", 5, 75.0, True, "Prism Wave", "trail", "rainbow", 700, 260),
        ("antarctica", "Antarctica", 6, 0.0, False, "Polar Landmark", "none", None, 0, 0),
    ]

    cont_area_sum = defaultdict(float)
    cont_count = defaultdict(int)
    for c in countries_out:
        cont_area_sum[c["continentId"]] += c["areaKm2"]
        cont_count[c["continentId"]] += 1

    continents_out = []
    for cid, cname, order, thresh, playable, rlabel, rtype, rid, rcoins, rxp in cont_defs:
        continents_out.append({
            "id": cid,
            "name": cname,
            "order": order,
            "unlockThresholdPct": thresh,
            "isConquestContinent": playable,
            "countryCount": cont_count[cid],
            "totalAreaKm2": round(cont_area_sum[cid], 1),
            "bonusCoins": rcoins,
            "bonusXp": rxp,
            "rewardLabel": rlabel,
            "rewardType": rtype,
            "rewardId": rid,
        })

    out = {
        "source": "Natural Earth 50m Admin 0 Countries (public domain)",
        "projection": "Robinson (world quantized 0..10000) + local cos(lat) equirectangular (gameplay)",
        "countryStandard": "UN 193 member states + 2 observers (PSX, VAT) + TWN/KOS",
        "worldWidth": 10000,
        "worldHeight": 10000,
        "continents": continents_out,
        "countries": countries_out,
        "antarcticaRings": antarctica_rings_w,
        "arcsWorld": arcs_world,
        "arcsLatLon": arcs_ll,
    }

    os.makedirs(os.path.dirname(out_path), exist_ok=True)
    with open(out_path, "w", encoding="utf-8") as fh:
        json.dump(out, fh, separators=(",", ":"))

    sz = os.path.getsize(out_path)
    print(f"Wrote {out_path} ({sz / 1024:.1f} KB)")
    print(f"Countries: {len(countries_out)}, Unique shared arcs: {len(arcs_world)}")
    for c in continents_out:
        print(f"  {c['name']:15s}: {c['countryCount']:3d} countries, {c['totalAreaKm2']:12,.1f} km²")

    # Sanity verify must-have small countries
    ids = {c["id"] for c in countries_out}
    for must in ["sgp", "lux", "mlt", "mco", "bhr", "mdv", "cyp", "qat"]:
        assert must in ids, f"MISSING MUST-HAVE: {must}"
    print("All 8 specified small countries verified present!")

    # Verify adjacency symmetry & shared-arc consistency
    cmap = {c["id"]: c for c in countries_out}
    for c in countries_out:
        for n in c["neighbors"]:
            assert c["id"] in cmap[n]["neighbors"], f"Asymmetric adjacency: {c['id']} <-> {n}"
    print("Adjacency symmetry verified 100%!")

if __name__ == "__main__":
    main()
