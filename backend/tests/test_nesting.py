"""
Unit tests for SheetNester.
"""

import unittest
import trimesh

from backend.models.material import MaterialProfile
from backend.models.machine import MachineProfile
from backend.core.slice_planner import SlicePlanner
from backend.core.slicer import MeshSlicer
from backend.core.nesting import SheetNester


class TestNesting(unittest.TestCase):
    def setUp(self):
        self.box = trimesh.creation.box(extents=[50.0, 50.0, 50.0])
        self.material = MaterialProfile.default_plywood_3mm()
        self.machine = MachineProfile.default_gravora()

    def test_nesting_on_150x150_sheets(self):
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

        all_slices = prim_slices + cross_slices
        sheets = SheetNester.nest(pieces=all_slices, machine=self.machine)

        self.assertGreaterEqual(len(sheets), 1)

        # Ensure all pieces were packed
        packed_ids = set()
        for sheet in sheets:
            self.assertEqual(sheet.width, 150.0)
            self.assertEqual(sheet.height, 150.0)
            for p_id in sheet.piece_ids:
                packed_ids.add(p_id)

        self.assertEqual(len(packed_ids), len(all_slices))


if __name__ == "__main__":
    unittest.main()

