"""
Cross-section slicing engine for GRAVORA Model Generator.
Cuts 3D meshes along specified planes and converts 3D intersection contours
into 2D planar Shapely polygons with local coordinate transforms.
"""

from typing import List, Dict, Any, Tuple, Optional
import numpy as np
import trimesh
from shapely.geometry import Polygon, MultiPolygon, LineString, box
from shapely.ops import polygonize, linemerge, unary_union
from shapely.validation import make_valid
import shapely

from backend.models.material import MaterialProfile


class Slice2D:
    """
    Represents a single 2D slice piece cut from the 3D model.
    """

    def __init__(
        self,
        piece_id: str,
        axis: str,
        slice_index: int,
        coordinate: float,
        polygon: Polygon,
        bounds_2d: Tuple[float, float, float, float],  # min_u, min_v, max_u, max_v
    ):
        self.piece_id = piece_id
        self.axis = axis
        self.slice_index = slice_index
        self.coordinate = coordinate
        self.polygon = polygon  # Shapely Polygon
        self.bounds_2d = bounds_2d  # (min_u, min_v, max_u, max_v)
        self.slots: List[Dict[str, Any]] = []

    @property
    def width(self) -> float:
        return round(self.bounds_2d[2] - self.bounds_2d[0], 2)

    @property
    def height(self) -> float:
        return round(self.bounds_2d[3] - self.bounds_2d[1], 2)

    @property
    def area(self) -> float:
        return round(float(self.polygon.area), 2)


class MeshSlicer:
    """
    Slices a 3D mesh along cutting planes and extracts 2D planar polygons.
    """

    @classmethod
    def slice_mesh(
        cls,
        mesh: trimesh.Trimesh,
        plan: Dict[str, Any],
        material: MaterialProfile,
    ) -> Tuple[List[Slice2D], List[Slice2D]]:
        """
        Slices the mesh along primary and cross axes.
        Returns:
            Tuple of (primary_slices, cross_slices)
        """
        primary_axis = plan["primary_axis"]  # usually "X"
        cross_axis = plan["cross_axis"]      # usually "Y"

        primary_slices: List[Slice2D] = []
        cross_slices: List[Slice2D] = []

        # Slice primary axis (e.g. X)
        for idx, coord in enumerate(plan["primary_coords"]):
            slices = cls._slice_at_plane(
                mesh=mesh,
                axis=primary_axis,
                coord=coord,
                slice_idx=idx + 1,
                min_area=material.min_piece_width * material.min_piece_width,
            )
            primary_slices.extend(slices)

        # Slice cross axis (e.g. Y)
        for idx, coord in enumerate(plan["cross_coords"]):
            slices = cls._slice_at_plane(
                mesh=mesh,
                axis=cross_axis,
                coord=coord,
                slice_idx=idx + 1,
                min_area=material.min_piece_width * material.min_piece_width,
            )
            cross_slices.extend(slices)

        return primary_slices, cross_slices

    @classmethod
    def _slice_at_plane(
        cls,
        mesh: trimesh.Trimesh,
        axis: str,
        coord: float,
        slice_idx: int,
        min_area: float = 9.0,
    ) -> List[Slice2D]:
        """
        Intersects the mesh with a plane perpendicular to the specified axis.
        Projects resulting 3D line segments onto the 2D local plane:
        - For X-axis plane (normal [1, 0, 0]): local coordinates are (Y, Z)
        - For Y-axis plane (normal [0, 1, 0]): local coordinates are (X, Z)
        - For Z-axis plane (normal [0, 0, 1]): local coordinates are (X, Y)
        """
        if axis == "X":
            plane_normal = [1.0, 0.0, 0.0]
            plane_origin = [coord, 0.0, 0.0]
            u_idx, v_idx = 1, 2  # (Y, Z)
        elif axis == "Y":
            plane_normal = [0.0, 1.0, 0.0]
            plane_origin = [0.0, coord, 0.0]
            u_idx, v_idx = 0, 2  # (X, Z)
        elif axis == "Z":
            plane_normal = [0.0, 0.0, 1.0]
            plane_origin = [0.0, 0.0, coord]
            u_idx, v_idx = 0, 1  # (X, Y)
        else:
            raise ValueError(f"Invalid axis: {axis}")

        # Compute line segment intersections
        lines_3d = trimesh.intersections.mesh_plane(
            mesh=mesh,
            plane_normal=plane_normal,
            plane_origin=plane_origin,
        )

        if len(lines_3d) == 0:
            return []

        # Project 3D line segments to 2D
        lines_2d = [
            LineString([(pt1[u_idx], pt1[v_idx]), (pt2[u_idx], pt2[v_idx])])
            for pt1, pt2 in lines_3d
            if not np.allclose(pt1[[u_idx, v_idx]], pt2[[u_idx, v_idx]])
        ]

        if not lines_2d:
            return []

        # Node line segments using unary_union and set_precision to ensure closed contours
        try:
            noded = shapely.set_precision(unary_union(lines_2d), grid_size=0.001)
        except Exception:
            noded = unary_union(lines_2d)

        polygons = list(polygonize(noded))

        # Robust recovery for non-manifold / open meshes:
        # If standard polygonize yielded no closed polygons due to gaps, merge lines and close endpoints
        if not polygons:
            try:
                merged = linemerge(lines_2d)
                geoms = merged.geoms if hasattr(merged, "geoms") else [merged]
                for g in geoms:
                    if isinstance(g, LineString):
                        coords = list(g.coords)
                        if len(coords) >= 3:
                            if not np.allclose(coords[0], coords[-1]):
                                coords.append(coords[0])  # Connect loose start & end
                            poly = make_valid(Polygon(coords))
                            if not poly.is_empty and poly.area >= min_area:
                                if isinstance(poly, Polygon):
                                    polygons.append(poly)
                                elif isinstance(poly, MultiPolygon):
                                    polygons.extend(list(poly.geoms))
            except Exception:
                pass

        # Clean and filter polygons
        valid_polys: List[Polygon] = []
        for poly in polygons:
            poly = make_valid(poly)
            if isinstance(poly, Polygon):
                if poly.area >= min_area and not poly.is_empty:
                    valid_polys.append(poly)
            elif isinstance(poly, MultiPolygon):
                for p in poly.geoms:
                    if p.area >= min_area and not p.is_empty:
                        valid_polys.append(p)

        result_slices: List[Slice2D] = []
        prefix = "A" if axis == "X" else ("B" if axis == "Y" else "C")

        for sub_idx, poly in enumerate(valid_polys):
            suffix = f"_{chr(65 + sub_idx)}" if len(valid_polys) > 1 else ""
            piece_id = f"{prefix}{slice_idx:02d}{suffix}"
            bounds = poly.bounds  # (min_u, min_v, max_u, max_v)

            s = Slice2D(
                piece_id=piece_id,
                axis=axis,
                slice_index=slice_idx,
                coordinate=coord,
                polygon=poly,
                bounds_2d=bounds,
            )
            result_slices.append(s)

        return result_slices
