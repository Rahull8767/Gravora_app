"""
Laser-ready SVG exporter for GRAVORA Model Generator.
Outputs 150 mm x 150 mm real-world millimetre SVGs with red vector cut lines (hairline)
and optional engrave text layers for LightBurn, LaserGRBL, and RDWorks.
"""

from typing import List, Dict, Any, Optional
import os
from shapely.geometry import Polygon, MultiPolygon
from shapely.affinity import rotate, translate

from backend.models.machine import MachineProfile
from backend.models.project import SheetInfo
from backend.core.slicer import Slice2D


class SvgExporter:
    """
    Exports laser bed sheets and pieces as production-grade SVG documents.
    """

    @classmethod
    def export_sheet_svg(
        cls,
        sheet: SheetInfo,
        pieces_dict: Dict[str, Slice2D],
        machine: MachineProfile,
        add_labels: bool = False,
        file_path: Optional[str] = None,
    ) -> str:
        """
        Generates SVG string for a 150x150 mm sheet and optionally writes to file.
        """
        w_mm = machine.bed_width
        h_mm = machine.bed_height

        svg_parts = [
            f'<?xml version="1.0" encoding="UTF-8"?>',
            f'<svg xmlns="http://www.w3.org/2000/svg"',
            f'     width="{w_mm}mm" height="{h_mm}mm"',
            f'     viewBox="0 0 {w_mm} {h_mm}">',
            f'  <defs>',
            f'    <style>',
            f'      .sheet-bg {{ fill: #FFFFFF; }}',
            f'      .laser-cut {{ stroke: #FF0000; stroke-width: 0.15; fill: #F7F3EB; stroke-linecap: round; stroke-linejoin: round; }}',
            f'      .laser-label {{ font-family: "Inter", -apple-system, sans-serif; font-size: 3.2px; fill: #0000FF; text-anchor: middle; dominant-baseline: middle; font-weight: bold; }}',
            f'      .sheet-border {{ stroke: #888888; stroke-width: 0.2; stroke-dasharray: 2, 2; fill: none; }}',
            f'      .watermark {{ font-family: "Cormorant Garamond", Georgia, serif; font-size: 3.5px; fill: #754416; font-weight: bold; }}',
            f'    </style>',
            f'  </defs>',
            f'  <!-- Sheet White Background and Bed Perimeter -->',
            f'  <rect class="sheet-bg" x="0" y="0" width="{w_mm}" height="{h_mm}" fill="#FFFFFF" />',
            f'  <rect class="sheet-border" x="0.5" y="0.5" width="{w_mm - 1}" height="{h_mm - 1}" fill="none" stroke="#888888" stroke-width="0.2" stroke-dasharray="2, 2" />',
            f'  <text class="watermark" x="4" y="8" fill="#754416" font-size="3.5">GRAVORA • Sheet {sheet.sheet_index:02d}</text>',
            f'  <g id="LASER_CUT" fill="#F7F3EB" stroke="#FF0000" stroke-width="0.15" stroke-linecap="round" stroke-linejoin="round">',
        ]

        label_elements = []

        for p_meta in sheet.pieces:
            p_id = p_meta["piece_id"]
            if p_id not in pieces_dict:
                continue

            slice_obj = pieces_dict[p_id]
            px = p_meta["x"]
            py = p_meta["y"]
            rot = p_meta.get("rotation", 0.0)

            # Transform original polygon to sheet coordinates
            poly = slice_obj.polygon
            min_u, min_v, _, _ = poly.bounds
            norm_poly = translate(poly, xoff=-min_u, yoff=-min_v)
            if rot != 0.0:
                rot_poly = rotate(norm_poly, angle=rot, origin=(0, 0))
                r_min_x, r_min_y, _, _ = rot_poly.bounds
                rot_poly = translate(rot_poly, xoff=-r_min_x, yoff=-r_min_y)
            else:
                rot_poly = norm_poly

            placed_poly = translate(rot_poly, xoff=px, yoff=py)

            # Generate path d for outer boundary and holes with explicit inline presentation
            path_d = cls.polygon_to_svg_path(placed_poly)
            svg_parts.append(f'    <path id="{p_id}" d="{path_d}" fill="#F7F3EB" stroke="#FF0000" stroke-width="0.15" />')

            if add_labels:
                centroid = placed_poly.centroid
                cx, cy = round(float(centroid.x), 2), round(float(centroid.y), 2)
                label_elements.append(
                    f'    <text class="laser-label" x="{cx}" y="{cy}" fill="#0000FF" font-size="3.2" text-anchor="middle" dominant-baseline="middle">{p_id}</text>'
                )

        svg_parts.append('  </g>')

        if add_labels and label_elements:
            svg_parts.append('  <g id="LASER_LABELS" fill="#0000FF">')
            svg_parts.extend(label_elements)
            svg_parts.append('  </g>')

        svg_parts.append('</svg>')
        svg_content = "\n".join(svg_parts)

        if file_path:
            os.makedirs(os.path.dirname(os.path.abspath(file_path)), exist_ok=True)
            with open(file_path, "w", encoding="utf-8") as f:
                f.write(svg_content)

        return svg_content

    @classmethod
    def polygon_to_svg_path(cls, geom) -> str:
        """
        Converts a Shapely Polygon or MultiPolygon to SVG path data d string.
        """
        d_tokens = []
        geoms = geom.geoms if hasattr(geom, "geoms") else [geom]

        for p in geoms:
            if not isinstance(p, Polygon) or p.is_empty:
                continue

            # Exterior ring
            ext_coords = list(p.exterior.coords)
            if len(ext_coords) >= 3:
                d_tokens.append(f"M {ext_coords[0][0]:.3f} {ext_coords[0][1]:.3f}")
                for x, y in ext_coords[1:]:
                    d_tokens.append(f"L {x:.3f} {y:.3f}")
                d_tokens.append("Z")

            # Interior rings (holes/slots)
            for interior in p.interiors:
                int_coords = list(interior.coords)
                if len(int_coords) >= 3:
                    d_tokens.append(f"M {int_coords[0][0]:.3f} {int_coords[0][1]:.3f}")
                    for x, y in int_coords[1:]:
                        d_tokens.append(f"L {x:.3f} {y:.3f}")
                    d_tokens.append("Z")

        return " ".join(d_tokens)

