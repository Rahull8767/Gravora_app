"""
Unit tests for SlicePlanner and MeshSlicer.
"""

import unittest
import trimesh

from backend.models.material import MaterialProfile
from backend.models.machine import MachineProfile
from backend.core.slice_planner import SlicePlanner
from backend.core.slicer import MeshSlicer


class TestSlicing(unittest.TestCase):
    def setUp(self):
        self.box = trimesh.creation.box(extents=[50.0, 50.0, 50.0])
        self.material = MaterialProfile.default_plywood_3mm()
        self.machine = MachineProfile.default_gravora()

    def test_slice_planner_coordinates(self):
        plan = SlicePlanner.plan(
            mesh=self.box,
            material=self.material,
            machine=self.machine,
            primary_axis="X",
            cross_axis="Y",
            target_count={"primary": 5, "cross": 5},
        )

        self.assertEqual(plan["primary_count"], 5)
        self.assertEqual(plan["cross_count"], 5)
        # Verify coordinates are inset from boundary
        self.assertTrue(all(-25.0 < c < 25.0 for c in plan["primary_coords"]))

    def test_mesh_slicer_generates_polygons(self):
        plan = SlicePlanner.plan(
            mesh=self.box,
            material=self.material,
            machine=self.machine,
            primary_axis="X",
            cross_axis="Y",
            target_count={"primary": 4, "cross": 4},
        )

        prim_slices, cross_slices = MeshSlicer.slice_mesh(
            mesh=self.box,
            plan=plan,
            material=self.material,
        )

        self.assertEqual(len(prim_slices), 4)
        self.assertEqual(len(cross_slices), 4)

        for s in prim_slices:
            self.assertTrue(s.piece_id.startswith("A"))
            self.assertGreater(s.area, 0.0)
            self.assertTrue(s.polygon.is_valid)

        for s in cross_slices:
            self.assertTrue(s.piece_id.startswith("B"))
            self.assertGreater(s.area, 0.0)
            self.assertTrue(s.polygon.is_valid)


if __name__ == "__main__":
    unittest.main()

