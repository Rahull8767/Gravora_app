"""
Unit tests for JointGenerator.
"""

import unittest
import trimesh

from backend.models.material import MaterialProfile
from backend.models.machine import MachineProfile
from backend.core.slice_planner import SlicePlanner
from backend.core.slicer import MeshSlicer
from backend.core.joint_generator import JointGenerator


class TestJointGenerator(unittest.TestCase):
    def setUp(self):
        # 60x60x60 cube centered at origin
        self.box = trimesh.creation.box(extents=[60.0, 60.0, 60.0])
        self.material = MaterialProfile.default_plywood_3mm()
        self.machine = MachineProfile.default_gravora()

    def test_interlocking_joints_creation(self):
        plan = SlicePlanner.plan(
            mesh=self.box,
            material=self.material,
            machine=self.machine,
            primary_axis="X",
            cross_axis="Y",
            target_count={"primary": 3, "cross": 3},
        )

        prim_slices, cross_slices = MeshSlicer.slice_mesh(
            mesh=self.box,
            plan=plan,
            material=self.material,
        )

        joints, warnings = JointGenerator.generate_joints(
            primary_slices=prim_slices,
            cross_slices=cross_slices,
            material=self.material,
        )

        # In a 3x3 grid inside a solid cube, every pair intersects: 3 * 3 = 9 joints
        self.assertEqual(len(joints), 9)

        # Check that slots were carved into slices
        for s in prim_slices:
            self.assertEqual(len(s.slots), 3)
            # All primary slots cut from bottom
            self.assertTrue(all(not sl["is_top_slot"] for sl in s.slots))

        for s in cross_slices:
            self.assertEqual(len(s.slots), 3)
            # All cross slots cut from top
            self.assertTrue(all(sl["is_top_slot"] for sl in s.slots))

        # Check slot width matches formula
        expected_w = self.material.slot_width
        self.assertAlmostEqual(joints[0].width, expected_w, delta=0.01)


if __name__ == "__main__":
    unittest.main()

