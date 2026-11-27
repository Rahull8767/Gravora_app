"""
Joint slot calibration comb generator for GRAVORA Model Generator.
Generates a laser-cut test comb with graduated slot widths (e.g. 3.00 to 3.30 mm)
so the user can physically verify the friction fit on actual material.
"""

from typing import List, Optional
import os
from shapely.geometry import Polygon, box
from shapely.ops import unary_union

from backend.models.machine import MachineProfile
from backend.core.svg_exporter import SvgExporter


class CalibrationGenerator:
    """
    Generates physical slot-width calibration combs for testing laser kerf and wood friction.
    """

    @classmethod
    def generate_comb_svg(
        cls,
        base_thickness: float = 3.0,
        slot_widths: Optional[List[float]] = None,
        machine: Optional[MachineProfile] = None,
        file_path: Optional[str] = None,
    ) -> str:
        """
        Creates an SVG containing two matching calibration combs that interlock:
        - Comb A: graduated test slots (e.g. 3.00, 3.05, 3.10, 3.15, 3.20, 3.25, 3.30 mm)
        - Comb B: a reference male tab piece with exact material thickness.
        """
        if slot_widths is None:
            slot_widths = [
                round(base_thickness - 0.15 + i * 0.05, 2)
                for i in range(8)
            ]

        w_mm = machine.bed_width if machine else 150.0
        h_mm = machine.bed_height if machine else 150.0

        comb_height = 35.0
        slot_depth = 18.0
        comb_spacing = 16.0
        comb_length = len(slot_widths) * comb_spacing + 20.0
        start_x = 10.0
        start_y = 20.0

        # Base comb bar
        base_bar = box(start_x, start_y, start_x + comb_length, start_y + comb_height)

        # Cutout slots
        slot_polys = []
        labels = []

        curr_x = start_x + 15.0
        for sw in slot_widths:
            # Slot cuts into the top of the comb
            s_poly = box(curr_x - sw / 2.0, start_y + comb_height - slot_depth, curr_x + sw / 2.0, start_y + comb_height + 1.0)
            slot_polys.append(s_poly)
            labels.append((curr_x, start_y + comb_height - slot_depth - 4.0, f"{sw:.2f}"))
            curr_x += comb_spacing

        # Boolean difference
        slots_union = unary_union(slot_polys)
        comb_poly = base_bar.difference(slots_union)

        # Mating male tab piece
        tab_y = start_y + comb_height + 25.0
        tab_bar = box(start_x, tab_y, start_x + 60.0, tab_y + 25.0)

        comb_path_d = SvgExporter.polygon_to_svg_path(comb_poly)
        tab_path_d = SvgExporter.polygon_to_svg_path(tab_bar)

        svg_parts = [
            f'<?xml version="1.0" encoding="UTF-8"?>',
            f'<svg xmlns="http://www.w3.org/2000/svg" width="{w_mm}mm" height="{h_mm}mm" viewBox="0 0 {w_mm} {h_mm}">',
            f'  <defs>',
            f'    <style>',
            f'      .laser-cut {{ stroke: #FF0000; stroke-width: 0.15; fill: #F7F3EB; }}',
            f'      .laser-label {{ font-family: sans-serif; font-size: 2.8px; fill: #0000FF; text-anchor: middle; font-weight: bold; }}',
            f'      .title {{ font-family: serif; font-size: 4px; fill: #754416; font-weight: bold; }}',
            f'    </style>',
            f'  </defs>',
            f'  <rect width="{w_mm}" height="{h_mm}" fill="#FFFFFF" />',
            f'  <text class="title" x="10" y="12" fill="#754416" font-size="4">GRAVORA • Slot Fit Calibration Comb ({base_thickness}mm)</text>',
            f'  <g id="LASER_CUT" fill="#F7F3EB" stroke="#FF0000" stroke-width="0.15">',
            f'    <path d="{comb_path_d}" fill="#F7F3EB" stroke="#FF0000" stroke-width="0.15" />',
            f'    <path d="{tab_path_d}" fill="#F7F3EB" stroke="#FF0000" stroke-width="0.15" />',
            f'  </g>',
            f'  <g id="LASER_LABELS" fill="#0000FF">',
        ]

        for lx, ly, text in labels:
            svg_parts.append(f'    <text class="laser-label" x="{lx}" y="{ly}" fill="#0000FF" font-size="2.8">{text}</text>')

        svg_parts.append(f'    <text class="laser-label" x="{start_x + 30.0}" y="{tab_y + 12.0}" fill="#0000FF" font-size="2.8">TEST TAB</text>')
        svg_parts.append('  </g>')
        svg_parts.append('</svg>')

        svg_content = "\n".join(svg_parts)

        if file_path:
            os.makedirs(os.path.dirname(os.path.abspath(file_path)), exist_ok=True)
            with open(file_path, "w", encoding="utf-8") as f:
                f.write(svg_content)

        return svg_content

