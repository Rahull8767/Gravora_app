"""
Unit tests for SvgExporter and DxfExporter.
"""

import unittest
import os
import trimesh

from backend.models.material import MaterialProfile
from backend.models.machine import MachineProfile
from backend.core.slice_planner import SlicePlanner
from backend.core.slicer import MeshSlicer
from backend.core.nesting import SheetNester
from backend.core.svg_exporter import SvgExporter
from backend.core.dxf_exporter import DxfExporter


class TestExport(unittest.TestCase):
    def setUp(self):
        self.box = trimesh.creation.box(extents=[40.0, 40.0, 40.0])
        self.material = MaterialProfile.default_plywood_3mm()
        self.machine = MachineProfile.default_gravora()

    def test_svg_export_dimensions_and_paths(self):
        plan = SlicePlanner.plan(
            mesh=self.box,
            material=self.material,
            machine=self.machine,
            primary_axis="X",
            cross_axis="Y",
            target_count={"primary": 2, "cross": 2},
        )

        prim_slices, cross_slices = MeshSlicer.slice_mesh(
            mesh=self.box,
            plan=plan,
            material=self.material,
        )

        all_slices = prim_slices + cross_slices
        sheets = SheetNester.nest(pieces=all_slices, machine=self.machine)
        pieces_dict = {p.piece_id: p for p in all_slices}

        sheet1 = sheets[0]
        svg_str = SvgExporter.export_sheet_svg(
            sheet=sheet1,
            pieces_dict=pieces_dict,
            machine=self.machine,
            add_labels=True,
        )

        # Verify real-world mm units
        self.assertIn('width="150.0mm"', svg_str)
        self.assertIn('height="150.0mm"', svg_str)
        self.assertIn('viewBox="0 0 150.0 150.0"', svg_str)
        self.assertIn('id="LASER_CUT"', svg_str)
        self.assertIn('id="LASER_LABELS"', svg_str)


if __name__ == "__main__":
    unittest.main()

