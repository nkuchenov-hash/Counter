"""Reproduce the nine reviewed vector outlines, genuine fills and sink.

Optional manual provenance check used by generate_category_icon_supplement.py
--verify-optics. It does not silently replace the owner-reviewed geometry:
it reconstructs it from the pinned upstream assets and compares the output.
Toolchain: svgpathtools 1.8.0, Shapely 2.1.2/GEOS 3.13.1,
numpy 2.6.0, scipy 1.17.0, Pillow 13.0.0, Inkscape 1.4.
"""
import math
import re
import subprocess
import tempfile
import xml.etree.ElementTree as ET
from pathlib import Path
from importlib.metadata import version


def verify_geometry(optical, data, sink, compact_svg):
    # Optional build-time dependencies only. Runtime Flutter loads pinned SVGs.
    import numpy as np
    from PIL import Image
    from scipy.ndimage import distance_transform_edt, maximum_filter
    from shapely import geos_version_string
    from shapely.geometry import LineString
    from shapely.ops import unary_union, polygonize
    from shapely.affinity import scale, translate
    from svgpathtools import parse_path

    for pkg, expected in optical["toolchain"].items():
        if pkg in {"geos", "Inkscape"}:
            continue
        assert version(pkg) == expected, (pkg, version(pkg), expected)
    assert geos_version_string == optical["toolchain"]["geos"]
    assert subprocess.check_output(["inkscape", "--version"]).decode().startswith("Inkscape 1.4")

    variants = optical["variants"]
    keys = list(variants)
    candidates = [data[variants[k][0]["source"]].decode() for k in keys[:-1]]
    candidates.append(re.sub(r'stroke-width="[^"]+"', 'stroke-width="1.2"', sink))
    # Work in a fresh directory, no checked-in artwork writes.
    with tempfile.TemporaryDirectory(prefix="category-optical-repro-") as work:
        root = Path(work)

        def tile(svg, x, y, size):
            doc = ET.fromstring(svg)
            for k, v in dict(x=x, y=y, width=size, height=size).items():
                doc.set(k, str(v))
            return ET.tostring(doc, encoding="unicode")

        def measure(row, name):
            px = 480
            parts = [f'<svg xmlns="http://www.w3.org/2000/svg" width="{len(row)*px}" height="{px}">']
            parts += [tile(svg, i*px, 0, px) for i, svg in enumerate(row)]
            parts += ["</svg>"]
            source = root / (name + ".svg")
            output = root / (name + ".png")
            source.write_text("".join(parts))
            subprocess.run(["inkscape", str(source), "--export-type=png",
                f"--export-filename={output}"], check=True, stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL)
            alpha = np.array(Image.open(output).convert("RGBA"))[:, :, 3] / 255
            result = []
            for i in range(len(row)):
                a = alpha[:, i*px:(i+1)*px]
                mask = a >= .5
                yy, xx = np.where(mask)
                d = distance_transform_edt(mask)
                median = np.median(d[(d > 0) & (d == maximum_filter(d, 3))])
                result.append([2*median/20, (xx.max()-xx.min()+1)/20,
                    (yy.max()-yy.min()+1)/20, a.sum()/400,
                    (xx.min()+xx.max()+1)/40, (yy.min()+yy.max()+1)/40])
            return result

        def geometry(svg):
            doc = ET.fromstring(svg)
            _, _, width, _ = map(float, doc.get("viewBox").split())
            step = width/24*.055
            results = []
            for node in doc.iter():
                if not node.tag.endswith("path"):
                    continue
                loops = []
                for sub in parse_path(node.get("d")).continuous_subpaths():
                    points = []
                    for seg in sub:
                        n = max(1, int(math.ceil(seg.length(error=1e-4)/step)))
                        points.extend([(seg.point(j/n).real, seg.point(j/n).imag) for j in range(n)])
                    if len(points) < 3:
                        continue
                    if points[0] != points[-1]:
                        points.append(points[0])
                    loops.append(points)
                if not loops:
                    continue
                polygons = list(polygonize(unary_union([LineString(x) for x in loops])))
                filled = []
                for poly in polygons:
                    p = poly.representative_point()
                    winding = 0
                    for loop in loops:
                        for (x0,y0),(x1,y1) in zip(loop,loop[1:]):
                            cross = (x1-x0)*(p.y-y0)-(p.x-x0)*(y1-y0)
                            if y0 <= p.y < y1 and cross > 0:
                                winding += 1
                            elif y1 <= p.y < y0 and cross < 0:
                                winding -= 1
                    if (winding % 2 if node.get("fill-rule") == "evenodd" else winding != 0):
                        filled.append(poly)
                if filled:
                    results.append(unary_union(filled))
            return unary_union(results)

        def fit(g):
            x0,y0,x1,y1 = g.bounds
            factor = 20.4/max(x1-x0,y1-y0)
            center = ((x0+x1)/2,(y0+y1)/2)
            return translate(scale(g, xfact=factor, yfact=factor, origin=center),
                12-center[0],12-center[1])

        def to_svg(g):
            def contour(r):
                return "M" + "L".join(f"{x:.3f},{y:.3f}" for x,y in r.coords[:-1]) + "Z"
            polys = [g] if g.geom_type == "Polygon" else list(g.geoms)
            path = "".join(contour(p.exterior) + "".join(contour(r) for r in p.interiors)
                for p in polys if p.geom_type == "Polygon")
            return f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24"><path fill="#151515" fill-rule="evenodd" d="{path}"/></svg>'

        def wrap(svg, stats):
            factor = 20.4/max(stats[1],stats[2])
            cx,cy = stats[4:]
            return ('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24">'
                    + tile(svg,12-cx*factor,12-cy*factor,24*factor) + "</svg>")

        base = [fit(geometry(svg)) for svg in candidates[:-1]]
        b = measure(candidates, "raw")[-1]
        factor = 20.4/max(b[1],b[2])
        adjusted_sink = re.sub(r'stroke-width="[^"]+"', f'stroke-width="{1.2/factor:.5f}"', sink)
        approved_sink = wrap(adjusted_sink,b)
        offsets = [0.0]*9
        for i in range(4):
            geoms = [fit(g.buffer(o,quad_segs=8,join_style="round")).simplify(.012,preserve_topology=True)
                      for g,o in zip(base,offsets)]
            new = [to_svg(g) for g in geoms] + [approved_sink]
            stats = measure(new,f"pass{i}")
            if all(1.15 <= x[0] <= 1.25 for x in stats):
                break
            for j,x in enumerate(stats[:9]):
                offsets[j] += .55*(1.2-x[0])

        def equivalent(svg, expected):
            # XML namespace prefix itself carries no geometry.
            return ET.tostring(ET.fromstring(svg)) == ET.tostring(ET.fromstring(expected))

        for k, svg in zip(keys, new):
            assert equivalent(svg, variants[k][0]["reviewed_svg"]), (k,"outline")
        originals = [compact_svg(data[variants[k][1]["source"]]) for k in keys[:-1]]
        b = measure(originals+[sink],"filled-raw")
        for k, svg, stats in zip(keys[:-1], originals, b):
            assert equivalent(wrap(svg,stats), variants[k][1]["reviewed_svg"]), (k,"filled")
    print("All 19 approved outline/fill variants reproduced from pinned source geometry")
