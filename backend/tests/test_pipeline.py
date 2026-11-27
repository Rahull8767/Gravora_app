"""
End-to-end integration test for GRAVORA Model Generator.
Tests low-poly lion test model through the complete 10-step pipeline.
"""

import unittest
import os
import shutil
import tempfile

from backend.models.material import MaterialProfile
from backend.models.machine import MachineProfile
from backend.models.project import ScalingConfig
from backend.core.pipeline import ModelGeneratorPipeline
from backend.tests.create_sample_model import create_lowpoly_lion


class TestPipeline(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.test_dir = os.path.join(tempfile.gettempdir(), "gravora_test_sample")
        os.makedirs(cls.test_dir, exist_ok=True)
        cls.stl_path = os.path.join(cls.test_dir, "lion.stl")

        # Use existing or generate sample lion STL
        if not os.path.exists(cls.stl_path):
            lion_mesh = create_lowpoly_lion()
            lion_mesh.export(cls.stl_path)

        cls.out_dir = os.path.join(tempfile.gettempdir(), "gravora_test_output")
        os.makedirs(cls.out_dir, exist_ok=True)

    def test_full_pipeline_lion_100mm(self):
        progress_events = []

        def on_progress(step_id, pct, msg):
            progress_events.append((step_id, pct, msg))

        scaling = ScalingConfig(
            maintain_proportions=True,
            target_height=100.0,
        )
        material = MaterialProfile.default_plywood_3mm()
        machine = MachineProfile.default_gravora()

        project = ModelGeneratorPipeline.run(
            file_path=self.stl_path,
            scaling=scaling,
            material=material,
            machine=machine,
            add_labels=True,
            output_dir=self.out_dir,
            progress_cb=on_progress,
        )

        # 1. Verification of scaled dimensions
        self.assertIsNotNone(project.scaled_dimensions)
        self.assertAlmostEqual(project.scaled_dimensions.height, 100.0, delta=0.5)

        # 2. Verification of piece count
        self.assertGreater(len(project.pieces), 8)
        self.assertLess(len(project.pieces), 45)

        # 3. Verification of sheets
        self.assertGreaterEqual(len(project.sheets), 1)

        # 4. Check that SVG files were produced on disk
        svg_files = [f for f in os.listdir(self.out_dir) if f.endswith(".svg")]
        self.assertGreaterEqual(len(svg_files), 1)

        # 5. Check assembly guide on disk
        guide_path = os.path.join(self.out_dir, "GRAVORA_Assembly_Guide.html")
        self.assertTrue(os.path.exists(guide_path))

        # 6. Check progress milestones
        event_ids = [e[0] for e in progress_events]
        self.assertIn("loading_mesh", event_ids)
        self.assertIn("scaling_model", event_ids)
        self.assertIn("generating_slices", event_ids)
        self.assertIn("creating_joints", event_ids)
        self.assertIn("validating_pieces", event_ids)
        self.assertIn("nesting", event_ids)
        self.assertIn("complete", event_ids)

        print(f"\nPipeline integration test succeeded!")
        print(f"Generated {len(project.pieces)} pieces on {len(project.sheets)} sheets.")
        print(f"Output SVGs in: {self.out_dir}")


if __name__ == "__main__":
    unittest.main()

