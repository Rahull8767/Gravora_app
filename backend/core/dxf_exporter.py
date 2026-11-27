"""
DXF Exporter for GRAVORA Model Generator.
Exports nested laser sheets to AutoCAD DXF format with millimetre units using ezdxf.
"""

from typing import Dict, Any, Optional
import os
import ezdxf
from shapely.geometry import Polygon
from shapely.affinity import rotate, translate

from backend.models.machine import MachineProfile
from backend.models.project import SheetInfo
from backend.core.slicer import Slice2D


class DxfExporter:
    """
    Exports sheets to DXF with separate layers for CUT and LABELS.
    """

    @classmethod
    def export_sheet_dxf(
        cls,
        sheet: SheetInfo,
        pieces_dict: Dict[str, Slice2D],
        machine: MachineProfile,
        add_labels: bool = False,
        file_path: Optional[str] = None,
    ) -> str:
        doc = ezdxf.new(dxfversion="R2010")
        doc.units = ezdxf.units.MM
        msp = doc.modelspace()

        # Layers
        doc.layers.add(name="CUT", color=1)  # Red
        doc.layers.add(name="LABELS", color=5)  # Blue
        doc.layers.add(name="BORDER", color=7)  # White/Light Gray

        # Sheet boundary
        w = machine.bed_width
        h = machine.bed_height
        msp.add_lwpolyline(
            [(0, 0), (w, 0), (w, h), (0, h), (0, 0)],
            dxfattribs={"layer": "BORDER"},
        )

        for p_meta in sheet.pieces:
            p_id = p_meta["piece_id"]
            if p_id not in pieces_dict:
                continue

            slice_obj = pieces_dict[p_id]
            px = p_meta["x"]
            py = p_meta["y"]
            rot = p_meta.get("rotation", 0.0)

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

            geoms = placed_poly.geoms if hasattr(placed_poly, "geoms") else [placed_poly]
            for p in geoms:
                if not isinstance(p, Polygon) or p.is_empty:
                    continue

                # In DXF Y axis is upwards, standard Cartesian
                # Add exterior
                ext_coords = [(pt[0], pt[1]) for pt in p.exterior.coords]
                msp.add_lwpolyline(ext_coords, close=True, dxfattribs={"layer": "CUT"})

                # Add interior holes
                for interior in p.interiors:
                    int_coords = [(pt[0], pt[1]) for pt in interior.coords]
                    msp.add_lwpolyline(int_coords, close=True, dxfattribs={"layer": "CUT"})

            if add_labels:
                c = placed_poly.centroid
                msp.add_text(
                    p_id,
                    dxfattribs={"layer": "LABELS", "height": 3.0},
                ).set_placement((float(c.x), float(c.y)))

        if file_path:
            os.makedirs(os.path.dirname(os.path.abspath(file_path)), exist_ok=True)
            doc.saveas(file_path)

        return file_path or ""

