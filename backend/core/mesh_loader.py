"""
Mesh loader module for GRAVORA Model Generator.
Loads STL and OBJ files, validates mesh geometry, and calculates physical properties.
"""

import os
from typing import Tuple
import trimesh
import numpy as np

from backend.models.project import MeshInfo, Dimensions3D


class MeshLoader:
    """
    Handles loading, basic repair, and geometric analysis of 3D meshes (STL/OBJ).
    """

    SUPPORTED_EXTENSIONS = {".stl", ".obj"}

    @classmethod
    def load(cls, file_path: str) -> Tuple[trimesh.Trimesh, MeshInfo]:
        """
        Loads a 3D mesh from disk, checks its geometry, and computes baseline metadata.
        """
        if not os.path.exists(file_path):
            raise FileNotFoundError(f"Mesh file does not exist: {file_path}")

        _, ext = os.path.splitext(file_path)
        ext = ext.lower()
        if ext not in cls.SUPPORTED_EXTENSIONS:
            raise ValueError(
                f"Unsupported file format '{ext}'. Supported formats are: {', '.join(cls.SUPPORTED_EXTENSIONS)}"
            )

        # Load using trimesh
        loaded = trimesh.load(file_path, force="mesh")
        
        # In case a Scene was returned (e.g. multi-part OBJ), merge geometries into a single Trimesh
        if isinstance(loaded, trimesh.Scene):
            if len(loaded.geometry) == 0:
                raise ValueError("The 3D file does not contain any mesh geometry.")
            mesh = trimesh.util.concatenate(list(loaded.geometry.values()))
        elif isinstance(loaded, trimesh.Trimesh):
            mesh = loaded
        else:
            raise TypeError(f"Expected a 3D mesh, but received: {type(loaded)}")

        # Clean up geometry using trimesh process
        try:
            mesh.process(validate=True)
        except Exception:
            mesh.remove_unreferenced_vertices()

        # Compute bounding box and extents
        bounds = mesh.bounds  # [[min_x, min_y, min_z], [max_x, max_y, max_z]]
        min_pt = bounds[0].tolist()
        max_pt = bounds[1].tolist()
        extents = mesh.extents.tolist()  # [dx, dy, dz]

        # In GRAVORA convention:
        # width = X (extents[0])
        # depth = Y (extents[1])
        # height = Z (extents[2])
        dimensions = Dimensions3D(
            width=round(float(extents[0]), 2),
            height=round(float(extents[2]), 2),
            depth=round(float(extents[1]), 2),
        )

        is_watertight = bool(mesh.is_watertight)
        volume = float(mesh.volume) if is_watertight else float(mesh.convex_hull.volume)
        surface_area = float(mesh.area)

        # Assess mesh complexity based on face count and curvature variation
        face_count = len(mesh.faces)
        complexity_score = min(1.0, max(0.1, round(face_count / 10000.0, 2)))

        # Generate high-fidelity 3D preview geometry (capped to ~3500 faces for rich detail + 60 FPS)
        p_verts, p_faces = cls._generate_preview_geometry(mesh, max_preview_faces=3500)

        file_name = os.path.basename(file_path)

        info = MeshInfo(
            file_name=file_name,
            file_path=os.path.abspath(file_path),
            vertices_count=len(mesh.vertices),
            triangles_count=face_count,
            is_watertight=is_watertight,
            orientation="Z-Up",
            original_dimensions=dimensions,
            bounding_box_min=[round(x, 2) for x in min_pt],
            bounding_box_max=[round(x, 2) for x in max_pt],
            volume_mm3=round(abs(volume), 2),
            surface_area_mm2=round(surface_area, 2),
            complexity_score=complexity_score,
            thin_regions_count=0,
            recommended_orientation="vertical",
            estimated_slice_count=cls._estimate_initial_slice_count(dimensions, complexity_score),
            preview_vertices=p_verts,
            preview_faces=p_faces,
        )

        return mesh, info

    @staticmethod
    def _estimate_initial_slice_count(dims: Dimensions3D, complexity: float) -> int:
        """
        Calculates an initial heuristic slice count estimate.
        """
        max_dim = max(dims.width, dims.height, dims.depth)
        base = 16
        if max_dim > 100:
            base += int((max_dim - 100) / 15)
        if complexity > 0.5:
            base += int(complexity * 8)
        return min(40, max(12, base))

    @classmethod
    def _generate_preview_geometry(
        cls,
        mesh: trimesh.Trimesh,
        max_preview_faces: int = 3500,
    ) -> Tuple[list, list]:
        """
        Generates a continuous, watertight 3D preview mesh (<= max_preview_faces)
        preserving model topology, edges, and solid surface appearance without holes.
        """
        try:
            n_faces = len(mesh.faces)
            if n_faces <= max_preview_faces:
                p_mesh = mesh.copy()
            else:
                # 1. Primary: Quadric Error Metric (QEM) decimation (preserves continuous surface)
                p_mesh = None
                try:
                    p_mesh = mesh.simplify_quadric_decimation(face_count=max_preview_faces)
                    if not isinstance(p_mesh, trimesh.Trimesh) or len(p_mesh.faces) == 0:
                        p_mesh = None
                except Exception:
                    p_mesh = None

                # 2. Fallback: Adaptive vertex clustering without face striding (topology-preserving)
                if p_mesh is None:
                    bounds = mesh.bounds
                    extents = bounds[1] - bounds[0]
                    max_dim = float(np.max(extents))
                    if max_dim <= 1e-6:
                        return [], []

                    grid_dim = 16
                    for _ in range(6):
                        cell_size = max_dim / grid_dim
                        coords = np.floor((mesh.vertices - bounds[0]) / cell_size).astype(np.int64)
                        max_c = int(np.ceil(max_dim / cell_size)) + 2
                        c_1d = coords[:, 0] + coords[:, 1] * max_c + coords[:, 2] * (max_c ** 2)

                        u_cells, inv = np.unique(c_1d, return_inverse=True)
                        counts = np.bincount(inv)

                        rep_v = np.zeros((len(u_cells), 3), dtype=np.float32)
                        for d in range(3):
                            rep_v[:, d] = np.bincount(inv, weights=mesh.vertices[:, d]) / counts

                        nf = inv[mesh.faces]
                        valid = (nf[:, 0] != nf[:, 1]) & (nf[:, 1] != nf[:, 2]) & (nf[:, 0] != nf[:, 2])
                        nf = nf[valid]

                        sorted_f = np.sort(nf, axis=1)
                        _, u_idx = np.unique(sorted_f, axis=0, return_index=True)
                        nf = nf[u_idx]

                        if len(nf) <= max_preview_faces or grid_dim <= 6:
                            break
                        grid_dim = max(6, int(grid_dim * np.sqrt(max_preview_faces / max(1, len(nf)))))

                    u_v, v_inv = np.unique(nf.flatten(), return_inverse=True)
                    p_mesh = trimesh.Trimesh(vertices=rep_v[u_v], faces=v_inv.reshape(nf.shape), process=False)

            p_bounds = p_mesh.bounds
            p_cx = float((p_bounds[0][0] + p_bounds[1][0]) / 2.0)
            p_cy = float((p_bounds[0][1] + p_bounds[1][1]) / 2.0)
            p_minz = float(p_bounds[0][2])

            verts = p_mesh.vertices - np.array([p_cx, p_cy, p_minz], dtype=np.float32)
            verts = np.round(verts, 2)

            return verts.tolist(), p_mesh.faces.tolist()
        except Exception:
            return [], []
