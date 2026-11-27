"""
Slice plane positioning and spacing calculator for GRAVORA Model Generator.
Determines exact coordinates for cutting planes ensuring robust structural thickness.
"""

from typing import List, Dict, Any
import numpy as np
import trimesh

from backend.models.material import MaterialProfile
from backend.models.machine import MachineProfile


class SlicePlanner:
    """
    Plans cutting plane coordinates along primary and cross axes.
    """

    @classmethod
    def plan(
        cls,
        mesh: trimesh.Trimesh,
        material: MaterialProfile,
        machine: MachineProfile,
        primary_axis: str = "X",
        cross_axis: str = "Y",
        target_count: Dict[str, int] = None,
    ) -> Dict[str, Any]:
        bounds = mesh.bounds  # [[min_x, min_y, min_z], [max_x, max_y, max_z]]
        min_pt, max_pt = bounds[0], bounds[1]

        axis_map = {"X": 0, "Y": 1, "Z": 2}
        p_idx = axis_map[primary_axis]
        c_idx = axis_map[cross_axis]

        p_min, p_max = float(min_pt[p_idx]), float(max_pt[p_idx])
        c_min, c_max = float(min_pt[c_idx]), float(max_pt[c_idx])

        p_span = p_max - p_min
        c_span = c_max - c_min

        # Calculate optimal slice count if not explicitly provided
        t = material.actual_thickness
        min_spacing = max(material.min_piece_width * 2.0, t * 2.5)

        if target_count is None:
            n_prim = int(np.clip(p_span / (min_spacing * 1.5), 6, 22))
            n_cross = int(np.clip(c_span / (min_spacing * 1.5), 6, 22))
        else:
            n_prim = target_count.get("primary", 10)
            n_cross = target_count.get("cross", 10)

        # Calculate positions using inset interior spacing
        primary_coords = cls._calculate_plane_coords(p_min, p_max, n_prim, t)
        cross_coords = cls._calculate_plane_coords(c_min, c_max, n_cross, t)

        return {
            "primary_axis": primary_axis,
            "cross_axis": cross_axis,
            "primary_count": len(primary_coords),
            "cross_count": len(cross_coords),
            "primary_coords": primary_coords,
            "cross_coords": cross_coords,
            "primary_spacing": round(p_span / (len(primary_coords) + 1), 2),
            "cross_spacing": round(c_span / (len(cross_coords) + 1), 2),
            "bounds": {
                "min": [round(float(v), 2) for v in min_pt],
                "max": [round(float(v), 2) for v in max_pt],
            },
        }

    @staticmethod
    def _calculate_plane_coords(start: float, end: float, count: int, thickness: float) -> List[float]:
        """
        Distributes cutting planes uniformly across the interior of the span,
        inset from the outer edges to prevent paper-thin tangential fragments.
        """
        span = end - start
        if count <= 1:
            return [round(start + span / 2.0, 3)]

        # Inset from extreme edges by at least 1.5 * thickness
        inset = max(thickness * 1.5, span * 0.05)
        usable_start = start + inset
        usable_end = end - inset

        if usable_end <= usable_start:
            return [round((start + end) / 2.0, 3)]

        coords = np.linspace(usable_start, usable_end, count)
        return [round(float(c), 3) for c in coords]

