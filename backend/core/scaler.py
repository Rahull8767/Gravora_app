"""
Model scaling engine for GRAVORA Model Generator.
Scales meshes uniformly (proportional) or non-uniformly, and positions
the model with its base resting at Z=0.
"""

from typing import Tuple, Optional
import copy
import trimesh
import numpy as np

from backend.models.project import Dimensions3D, ScalingConfig


class MeshScaler:
    """
    Applies proportional or non-proportional scaling to a 3D mesh
    based on target physical dimensions in millimetres.
    """

    @classmethod
    def scale(
        cls,
        mesh: trimesh.Trimesh,
        config: ScalingConfig,
        realign_base: bool = True,
    ) -> Tuple[trimesh.Trimesh, Dimensions3D, float]:
        """
        Scales a mesh and returns (scaled_mesh, new_dimensions, scale_factor).
        
        Args:
            mesh: The source trimesh.Trimesh
            config: ScalingConfig with maintain_proportions and target dims
            realign_base: If True, translates the mesh so minimum Z is at 0,
                          and centers X and Y.
        """
        scaled_mesh = mesh.copy()
        extents = scaled_mesh.extents  # [dx, dy, dz] -> [width, depth, height]
        orig_w = float(extents[0])
        orig_d = float(extents[1])
        orig_h = float(extents[2])

        if orig_h <= 0 or orig_w <= 0 or orig_d <= 0:
            raise ValueError("Mesh extents must be strictly positive.")

        scale_factor = 1.0

        if config.maintain_proportions:
            # Determine scale factor based on the primary specified dimension
            if config.target_height is not None and config.target_height > 0:
                scale_factor = config.target_height / orig_h
            elif config.target_width is not None and config.target_width > 0:
                scale_factor = config.target_width / orig_w
            elif config.target_depth is not None and config.target_depth > 0:
                scale_factor = config.target_depth / orig_d
            else:
                scale_factor = 1.0

            scaled_mesh.apply_scale(scale_factor)
        else:
            # Non-uniform scaling
            sx = (config.target_width / orig_w) if (config.target_width and config.target_width > 0) else 1.0
            sy = (config.target_depth / orig_d) if (config.target_depth and config.target_depth > 0) else 1.0
            sz = (config.target_height / orig_h) if (config.target_height and config.target_height > 0) else 1.0

            scale_matrix = np.diag([sx, sy, sz, 1.0])
            scaled_mesh.apply_transform(scale_matrix)
            scale_factor = sz  # primary factor for reference

        if realign_base:
            bounds = scaled_mesh.bounds
            min_pt = bounds[0]
            max_pt = bounds[1]
            
            # Center X and Y around origin, put Z_min at 0.0
            center_x = (min_pt[0] + max_pt[0]) / 2.0
            center_y = (min_pt[1] + max_pt[1]) / 2.0
            min_z = min_pt[2]

            translation = np.array([-center_x, -center_y, -min_z])
            scaled_mesh.apply_translation(translation)

        new_extents = scaled_mesh.extents
        new_dimensions = Dimensions3D(
            width=round(float(new_extents[0]), 2),
            height=round(float(new_extents[2]), 2),
            depth=round(float(new_extents[1]), 2),
        )

        return scaled_mesh, new_dimensions, scale_factor

