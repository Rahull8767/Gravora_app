"""
Automatic slicing orientation optimizer for GRAVORA Model Generator.
Evaluates candidate slicing axes and selects the optimal configuration.
"""

from typing import Dict, Any, List
import trimesh
import numpy as np

from backend.models.material import MaterialProfile
from backend.models.machine import MachineProfile


class OrientationOptimizer:
    """
    Evaluates candidate slicing axes and construction strategies.
    """

    @classmethod
    def evaluate(
        cls,
        mesh: trimesh.Trimesh,
        material: MaterialProfile,
        machine: MachineProfile,
    ) -> Dict[str, Any]:
        extents = mesh.extents
        width, depth, height = float(extents[0]), float(extents[1]), float(extents[2])

        # Candidate 1: Standard Vertical Orthogonal (X primary, Y cross)
        # Slices in YZ planes and XZ planes, vertical slots along Z.
        score_xy = cls._score_configuration(
            primary_span=width,
            cross_span=depth,
            vertical_span=height,
            primary_name="X-axis (YZ planes)",
            cross_name="Y-axis (XZ planes)",
            machine=machine,
            material=material,
        )

        # Candidate 2: Inverted Vertical (Y primary, X cross)
        score_yx = cls._score_configuration(
            primary_span=depth,
            cross_span=width,
            vertical_span=height,
            primary_name="Y-axis (XZ planes)",
            cross_name="X-axis (YZ planes)",
            machine=machine,
            material=material,
        )

        # Candidate 3: Horizontal Slices (Z horizontal, X vertical spine)
        score_zx = cls._score_configuration(
            primary_span=height,
            cross_span=width,
            vertical_span=depth,
            primary_name="Z-axis (XY planes)",
            cross_name="X-axis (YZ planes)",
            machine=machine,
            material=material,
        )

        candidates = [
            {"id": "vertical_xy", "name": "Vertical X-Y Interlocking", **score_xy},
            {"id": "vertical_yx", "name": "Vertical Y-X Interlocking", **score_yx},
            {"id": "horizontal_zx", "name": "Horizontal Stack with Spine", **score_zx},
        ]

        # Sort by total score descending
        candidates.sort(key=lambda c: c["score"], reverse=True)
        best = candidates[0]

        return {
            "recommended_strategy": best["id"],
            "recommended_label": best["name"],
            "axis": "Z" if "vertical" in best["id"] else "XY",
            "candidates": candidates,
            "primary_axis": "X" if best["id"] == "vertical_xy" else ("Y" if best["id"] == "vertical_yx" else "Z"),
            "cross_axis": "Y" if best["id"] == "vertical_xy" else "X",
            "reasoning": (
                f"Selected {best['name']} based on maximum silhouette preservation "
                f"and optimal sheet fit ({best['estimated_sheets']} sheets estimated)."
            ),
        }

    @classmethod
    def _score_configuration(
        cls,
        primary_span: float,
        cross_span: float,
        vertical_span: float,
        primary_name: str,
        cross_name: str,
        machine: MachineProfile,
        material: MaterialProfile,
    ) -> Dict[str, Any]:
        bed_max = max(machine.usable_width, machine.usable_height)

        # Penalty if individual piece dimensions exceed machine bed
        fits_bed = (vertical_span <= bed_max) and (primary_span <= bed_max) and (cross_span <= bed_max)
        bed_penalty = 0.0 if fits_bed else 50.0

        # Spacing
        spacing = max(material.actual_thickness * 2.5, 8.0)
        n_prim = max(4, int(primary_span / spacing))
        n_cross = max(4, int(cross_span / spacing))
        total_pieces = n_prim + n_cross

        # Approximate sheet requirement
        avg_piece_area = (vertical_span * max(primary_span, cross_span) * 0.4)
        bed_area = machine.usable_width * machine.usable_height
        est_sheets = max(1, int(np.ceil((total_pieces * avg_piece_area) / (bed_area * 0.65))))

        # Silhouette stability bonus: vertical pieces resting flat have superior gravity lock
        stability_bonus = 20.0 if "Vertical" in primary_name or "Y-axis" in primary_name else 5.0

        score = 100.0 - bed_penalty - (est_sheets * 5.0) + stability_bonus

        return {
            "primary_slices": n_prim,
            "cross_slices": n_cross,
            "total_slices": total_pieces,
            "estimated_sheets": est_sheets,
            "fits_laser_bed": fits_bed,
            "score": round(max(0.0, score), 1),
        }

