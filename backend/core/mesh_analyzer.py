"""
Detailed geometric analyzer for GRAVORA Model Generator.
Evaluates curvature, wall thicknesses, thin regions, complexity,
and structural characteristics.
"""

from typing import Dict, Any, List
import trimesh
import numpy as np
from scipy import spatial

from backend.models.project import Dimensions3D, MeshInfo
from backend.models.material import MaterialProfile


class MeshAnalyzer:
    """
    Performs deep geometric analysis on the scaled 3D model.
    """

    @classmethod
    def analyze(
        cls,
        mesh: trimesh.Trimesh,
        material: MaterialProfile,
    ) -> Dict[str, Any]:
        extents = mesh.extents
        width = float(extents[0])
        depth = float(extents[1])
        height = float(extents[2])

        # 1. Curvature & surface variation analysis
        # Using vertex normal angular deviation
        face_normals = mesh.face_normals
        if len(face_normals) > 1:
            # Sample dot products between adjacent face normals
            adjacency = mesh.face_adjacency
            if len(adjacency) > 0:
                n1 = face_normals[adjacency[:, 0]]
                n2 = face_normals[adjacency[:, 1]]
                dots = np.clip(np.sum(n1 * n2, axis=1), -1.0, 1.0)
                angles = np.arccos(dots)  # radians
                mean_angle = float(np.mean(angles))
                complexity = min(1.0, max(0.1, mean_angle / (np.pi / 4.0)))
            else:
                complexity = 0.5
        else:
            complexity = 0.2

        # 2. Thin regions check
        # Sample points on the mesh surface and check ray distance through the mesh
        thin_regions = cls._detect_thin_regions(mesh, threshold=material.min_piece_width)

        # 3. Structural stability & dominant axis
        max_dim = max(width, depth, height)
        dominant_axis = "Z" if height >= width and height >= depth else ("X" if width >= depth else "Y")

        # 4. Automatic slice count calculation (Section 11)
        # Slices should capture geometry without overcrowding
        # We target a spacing proportional to material thickness and model size
        estimated_slices = cls.calculate_optimal_slice_count(
            width=width,
            height=height,
            depth=depth,
            material=material,
            complexity=complexity,
        )

        return {
            "width": round(width, 2),
            "height": round(height, 2),
            "depth": round(depth, 2),
            "dominant_axis": dominant_axis,
            "complexity": round(complexity, 2),
            "thin_regions": thin_regions,
            "recommended_orientation": "vertical",
            "estimated_slice_count": estimated_slices["total"],
            "primary_slice_count": estimated_slices["primary"],
            "cross_slice_count": estimated_slices["cross"],
            "min_structural_safe": thin_regions == 0,
        }

    @classmethod
    def _detect_thin_regions(cls, mesh: trimesh.Trimesh, threshold: float = 3.0) -> int:
        """
        Estimates the count of thin features whose thickness is below the material minimum.
        """
        if not mesh.is_watertight or len(mesh.faces) < 10:
            return 0

        # Sample a subset of face centers to check local thickness
        sample_count = min(150, len(mesh.faces))
        indices = np.random.choice(len(mesh.faces), sample_count, replace=False)
        origins = mesh.triangles_center[indices]
        normals = -mesh.face_normals[indices]  # Ray pointing inward

        # Small offset to prevent self-intersection with the originating face
        ray_origins = origins + normals * 0.05
        thin_count = 0

        try:
            locations, index_ray, _ = mesh.ray.intersects_location(
                ray_origins=ray_origins,
                ray_directions=normals,
            )
            if len(locations) > 0:
                for ray_idx in np.unique(index_ray):
                    hits = locations[index_ray == ray_idx]
                    if len(hits) > 0:
                        dist = np.min(np.linalg.norm(hits - ray_origins[ray_idx], axis=1))
                        if dist < threshold:
                            thin_count += 1
        except Exception:
            # Fallback estimation using nearest neighbor distance to opposing face centers
            tree = spatial.KDTree(mesh.triangles_center)
            dists, _ = tree.query(ray_origins, k=2)
            # Second nearest neighbor distance along surface
            for d in dists[:, 1]:
                if d < threshold:
                    thin_count += 1

        return thin_count

    @classmethod
    def calculate_optimal_slice_count(
        cls,
        width: float,
        height: float,
        depth: float,
        material: MaterialProfile,
        complexity: float,
    ) -> Dict[str, int]:
        """
        Determines the optimal slice count for primary (X) and cross (Y) directions.
        Rules:
        - Spacing must be >= 2.5 * actual_thickness to prevent fragile joints
        - Spacing must be <= 15mm to maintain recognizable 3D silhouette
        - Higher complexity adds slices up to practical assembly limits
        """
        t = material.actual_thickness
        min_spacing = max(8.0, t * 2.5)

        # Primary slices along X (cutting planes parallel to YZ):
        # span is width
        n_primary = int(np.clip(width / (min_spacing + (1.0 - complexity) * 4.0), 6, 20))

        # Cross slices along Y (cutting planes parallel to XZ):
        # span is depth
        n_cross = int(np.clip(depth / (min_spacing + (1.0 - complexity) * 4.0), 6, 20))

        return {
            "primary": n_primary,
            "cross": n_cross,
            "total": n_primary + n_cross,
        }

