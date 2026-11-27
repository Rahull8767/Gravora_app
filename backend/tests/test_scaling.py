"""
Unit tests for MeshScaler.
"""

import unittest
import numpy as np
import trimesh

from backend.models.project import ScalingConfig
from backend.core.scaler import MeshScaler


class TestMeshScaler(unittest.TestCase):
    def setUp(self):
        # Create a test box: width=40, depth=60, height=80
        self.box = trimesh.creation.box(extents=[40.0, 60.0, 80.0])

    def test_proportional_scaling_by_height(self):
        config = ScalingConfig(maintain_proportions=True, target_height=100.0)
        scaled_mesh, dims, factor = MeshScaler.scale(self.box, config)

        self.assertAlmostEqual(dims.height, 100.0, delta=0.1)
        self.assertAlmostEqual(dims.width, 50.0, delta=0.1)
        self.assertAlmostEqual(dims.depth, 75.0, delta=0.1)
        self.assertAlmostEqual(factor, 1.25, delta=0.01)

    def test_base_resting_at_zero(self):
        config = ScalingConfig(maintain_proportions=True, target_height=120.0)
        scaled_mesh, dims, _ = MeshScaler.scale(self.box, config, realign_base=True)

        min_z = scaled_mesh.bounds[0][2]
        self.assertAlmostEqual(min_z, 0.0, delta=0.01)

    def test_non_uniform_scaling(self):
        config = ScalingConfig(
            maintain_proportions=False,
            target_width=100.0,
            target_depth=50.0,
            target_height=150.0,
        )
        scaled_mesh, dims, _ = MeshScaler.scale(self.box, config)

        self.assertAlmostEqual(dims.width, 100.0, delta=0.1)
        self.assertAlmostEqual(dims.depth, 50.0, delta=0.1)
        self.assertAlmostEqual(dims.height, 150.0, delta=0.1)


if __name__ == "__main__":
    unittest.main()

