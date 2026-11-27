"""
Interlocking joint generator for GRAVORA Model Generator.
Detects 3D slice intersections, computes overlap intervals, validates structural thickness,
and creates precision half-lap interlocking slots with lead-in assembly chamfers.
"""

from typing import List, Dict, Any, Tuple, Optional
import numpy as np
from shapely.geometry import Polygon, MultiPolygon, LineString, box
from shapely.validation import make_valid

from backend.models.material import MaterialProfile
from backend.core.slicer import Slice2D


class JointInfo:
    """
    Metadata for an interlocking joint between two slices.
    """

    def __init__(
        self,
        joint_id: str,
        slice_a_id: str,
        slice_b_id: str,
        x_coord: float,
        y_coord: float,
        z_start: float,
        z_end: float,
        z_mid: float,
        width: float,
        status: str = "valid",
    ):
        self.joint_id = joint_id
        self.slice_a_id = slice_a_id  # Primary slice (e.g. X-axis, slot cuts from bottom)
        self.slice_b_id = slice_b_id  # Cross slice (e.g. Y-axis, slot cuts from top)
        self.x_coord = x_coord
        self.y_coord = y_coord
        self.z_start = z_start
        self.z_end = z_end
        self.z_mid = z_mid
        self.width = width
        self.status = status

    @property
    def total_height(self) -> float:
        return round(self.z_end - self.z_start, 2)


class JointGenerator:
    """
    Computes and carves interlocking half-lap slots into intersecting 2D slices.
    """

    @classmethod
    def generate_joints(
        cls,
        primary_slices: List[Slice2D],
        cross_slices: List[Slice2D],
        material: MaterialProfile,
    ) -> Tuple[List[JointInfo], List[Dict[str, Any]]]:
        """
        Generates interlocking slots for all intersecting pairs of primary and cross slices.
        Modifies slice.polygon in-place by subtracting slot geometry.
        Returns:
            Tuple of (joints_list, warnings_list)
        """
        joints: List[JointInfo] = []
        warnings: List[Dict[str, Any]] = []
        joint_counter = 1

        slot_w = material.slot_width
        min_depth = max(material.min_structural_thickness * 1.5, material.actual_thickness * 1.8)
        lead_in = material.lead_in_chamfer

        for s_prim in primary_slices:
            for s_cross in cross_slices:
                # Primary slice has coordinate X = x_coord, local plane (Y, Z) -> (u, v)
                # Cross slice has coordinate Y = y_coord, local plane (X, Z) -> (u, v)
                x_coord = s_prim.coordinate
                y_coord = s_cross.coordinate

                # Find vertical overlap intervals along the intersection line (x_coord, y_coord, Z)
                overlap_intervals = cls._find_overlap_intervals(
                    s_prim=s_prim,
                    s_cross=s_cross,
                    u_prim=y_coord,
                    u_cross=x_coord,
                )

                for z_min, z_max, p_min, c_max in overlap_intervals:
                    height = z_max - z_min
                    if height < min_depth:
                        # Overlap height is too shallow for a structurally sound joint
                        continue

                    z_mid = (z_min + z_max) / 2.0
                    half_height = height / 2.0

                    if half_height < material.min_structural_thickness:
                        warnings.append({
                            "type": "warning",
                            "code": "TIGHT_STRUCTURAL_THICKNESS",
                            "message": (
                                f"Joint between {s_prim.piece_id} and {s_cross.piece_id} "
                                f"has tight remaining material ({round(half_height, 1)} mm)."
                            ),
                            "pieces": [s_prim.piece_id, s_cross.piece_id],
                        })

                    joint_id = f"J{joint_counter:03d}"
                    joint_counter += 1

                    # Open mouth extends all the way to exterior boundary edge of each piece!
                    v_open_prim = min(p_min, z_min)
                    v_open_cross = max(c_max, z_max)

                    # Create Slot for Primary Slice (cuts from bottom exterior edge up to z_mid)
                    slot_prim_poly = cls._create_slot_polygon(
                        u_center=y_coord,
                        v_open=v_open_prim,
                        v_root=z_mid,
                        width=slot_w,
                        cuts_from_bottom=True,
                        lead_in=lead_in,
                    )

                    # Create Slot for Cross Slice (cuts from top exterior edge down to z_mid)
                    slot_cross_poly = cls._create_slot_polygon(
                        u_center=x_coord,
                        v_open=v_open_cross,
                        v_root=z_mid,
                        width=slot_w,
                        cuts_from_bottom=False,
                        lead_in=lead_in,
                    )

                    # Boolean subtraction from primary slice
                    new_prim_poly = s_prim.polygon.difference(slot_prim_poly)
                    new_prim_poly = make_valid(new_prim_poly)

                    # Boolean subtraction from cross slice
                    new_cross_poly = s_cross.polygon.difference(slot_cross_poly)
                    new_cross_poly = make_valid(new_cross_poly)

                    # MultiPolygon cleanup: retain dominant body if slot trimmed a peripheral sliver
                    if isinstance(new_prim_poly, MultiPolygon):
                        valid_geoms = [g for g in new_prim_poly.geoms if g.area >= material.min_piece_width ** 2]
                        if valid_geoms:
                            new_prim_poly = max(valid_geoms, key=lambda g: g.area)

                    if isinstance(new_cross_poly, MultiPolygon):
                        valid_geoms = [g for g in new_cross_poly.geoms if g.area >= material.min_piece_width ** 2]
                        if valid_geoms:
                            new_cross_poly = max(valid_geoms, key=lambda g: g.area)

                    # Verify pieces didn't get destroyed
                    if new_prim_poly.is_empty or new_cross_poly.is_empty:
                        warnings.append({
                            "type": "error",
                            "code": "JOINT_SEVERED_PIECE",
                            "message": f"Joint {joint_id} would sever piece geometry. Skipped.",
                            "pieces": [s_prim.piece_id, s_cross.piece_id],
                        })
                        continue

                    # Update slice geometries
                    s_prim.polygon = new_prim_poly
                    s_cross.polygon = new_cross_poly

                    # Record slot metadata in slices
                    s_prim.slots.append({
                        "joint_id": joint_id,
                        "mating_piece_id": s_cross.piece_id,
                        "center_pos": y_coord,
                        "depth": round(z_mid - z_min, 2),
                        "width": slot_w,
                        "is_top_slot": False,
                        "slot_start": round(z_min, 2),
                        "slot_end": round(z_mid, 2),
                    })

                    s_cross.slots.append({
                        "joint_id": joint_id,
                        "mating_piece_id": s_prim.piece_id,
                        "center_pos": x_coord,
                        "depth": round(z_max - z_mid, 2),
                        "width": slot_w,
                        "is_top_slot": True,
                        "slot_start": round(z_mid, 2),
                        "slot_end": round(z_max, 2),
                    })

                    joint_info = JointInfo(
                        joint_id=joint_id,
                        slice_a_id=s_prim.piece_id,
                        slice_b_id=s_cross.piece_id,
                        x_coord=round(x_coord, 2),
                        y_coord=round(y_coord, 2),
                        z_start=round(z_min, 2),
                        z_end=round(z_max, 2),
                        z_mid=round(z_mid, 2),
                        width=slot_w,
                    )
                    joints.append(joint_info)

        return joints, warnings

    @classmethod
    def _find_overlap_intervals(
        cls,
        s_prim: Slice2D,
        s_cross: Slice2D,
        u_prim: float,
        u_cross: float,
    ) -> List[Tuple[float, float, float, float]]:
        """
        Finds 1D vertical Z intervals where both slices have solid material,
        alongside each piece's local vertical exterior boundary extent (p_min, c_max).
        """
        # Intersect Primary Slice with line u = u_prim
        line_prim = LineString([(u_prim, -10000.0), (u_prim, 10000.0)])
        inter_prim = s_prim.polygon.intersection(line_prim)

        intervals_prim = cls._extract_z_intervals(inter_prim)
        if not intervals_prim:
            return []

        # Intersect Cross Slice with line u = u_cross
        line_cross = LineString([(u_cross, -10000.0), (u_cross, 10000.0)])
        inter_cross = s_cross.polygon.intersection(line_cross)

        intervals_cross = cls._extract_z_intervals(inter_cross)
        if not intervals_cross:
            return []

        # Calculate overlap intervals alongside each piece's boundary extent
        overlaps: List[Tuple[float, float, float, float]] = []
        for p_min, p_max in intervals_prim:
            for c_min, c_max in intervals_cross:
                start = max(p_min, c_min)
                end = min(p_max, c_max)
                if end - start > 0.5:
                    overlaps.append((start, end, p_min, c_max))

        return overlaps

    @staticmethod
    def _extract_z_intervals(geom) -> List[Tuple[float, float]]:
        """
        Extracts min and max vertical (v/Z) coordinates from 2D intersection line segments.
        """
        intervals = []
        if geom.is_empty:
            return []

        geoms = geom.geoms if hasattr(geom, "geoms") else [geom]
        for g in geoms:
            if isinstance(g, LineString):
                coords = list(g.coords)
                if len(coords) >= 2:
                    z_vals = [pt[1] for pt in coords]
                    z_min = min(z_vals)
                    z_max = max(z_vals)
                    if z_max - z_min > 0.1:
                        intervals.append((z_min, z_max))
        return intervals

    @classmethod
    def _create_slot_polygon(
        cls,
        u_center: float,
        v_open: float,
        v_root: float,
        width: float,
        cuts_from_bottom: bool,
        lead_in: float = 0.5,
    ) -> Polygon:
        """
        Creates a slot cutout polygon with an extended open mouth and lead-in chamfers.
        """
        half_w = width / 2.0
        u_left = u_center - half_w
        u_right = u_center + half_w
        ext = 1.0  # Extend 1mm past open edge to ensure clean cut

        if cuts_from_bottom:
            # Open at bottom (v_open), root at top (v_root > v_open)
            v_bot = v_open - ext
            v_top = v_root

            # Polygon with chamfered mouth
            if lead_in > 0 and (v_top - v_open) > lead_in * 2:
                points = [
                    (u_left - lead_in, v_bot),
                    (u_left, v_open + lead_in),
                    (u_left, v_top),
                    (u_right, v_top),
                    (u_right, v_open + lead_in),
                    (u_right + lead_in, v_bot),
                ]
            else:
                points = [
                    (u_left, v_bot),
                    (u_left, v_top),
                    (u_right, v_top),
                    (u_right, v_bot),
                ]
        else:
            # Open at top (v_open), root at bottom (v_root < v_open)
            v_top = v_open + ext
            v_bot = v_root

            if lead_in > 0 and (v_open - v_bot) > lead_in * 2:
                points = [
                    (u_left - lead_in, v_top),
                    (u_left, v_open - lead_in),
                    (u_left, v_bot),
                    (u_right, v_bot),
                    (u_right, v_open - lead_in),
                    (u_right + lead_in, v_top),
                ]
            else:
                points = [
                    (u_left, v_top),
                    (u_left, v_bot),
                    (u_right, v_bot),
                    (u_right, v_top),
                ]

        return Polygon(points)

