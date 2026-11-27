"""
API endpoint tests for GRAVORA Geometry Engine.
"""

import unittest
import os
import time
from fastapi.testclient import TestClient

from backend.main import app
from backend.tests.create_sample_model import create_lowpoly_lion


class TestAPI(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.client = TestClient(app)
        cls.test_dir = os.path.join(os.path.dirname(__file__), "..", "..", "sample_models")
        os.makedirs(cls.test_dir, exist_ok=True)
        cls.stl_path = os.path.join(cls.test_dir, "lion.stl")
        if not os.path.exists(cls.stl_path):
            lion = create_lowpoly_lion()
            lion.export(cls.stl_path)

    def test_health(self):
        res = self.client.get("/api/health")
        self.assertEqual(res.status_code, 200)
        data = res.json()
        self.assertEqual(data["status"], "ok")
        self.assertEqual(data["brand"], "GRAVORA")

    def test_import_endpoint(self):
        with open(self.stl_path, "rb") as f:
            res = self.client.post(
                "/api/import",
                files={"file": ("lion.stl", f, "application/octet-stream")},
            )
        self.assertEqual(res.status_code, 200)
        data = res.json()
        self.assertTrue(data["success"])
        self.assertIn("mesh_info", data)
        self.assertEqual(data["mesh_info"]["file_name"], "lion.stl")

    def test_analyze_endpoint(self):
        payload = {
            "file_path": os.path.abspath(self.stl_path),
            "scaling": {"maintain_proportions": True, "target_height": 100.0},
            "material": {
                "name": "3 mm Plywood",
                "nominal_thickness": 3.0,
                "actual_thickness": 3.15,
                "laser_kerf": 0.12,
                "joint_clearance": 0.05,
            },
            "machine": {
                "name": "GRAVORA 150×150",
                "bed_width": 150.0,
                "bed_height": 150.0,
            },
        }
        res = self.client.post("/api/analyze", json=payload)
        self.assertEqual(res.status_code, 200)
        data = res.json()
        self.assertIn("scaled_dimensions", data)
        self.assertIn("analysis", data)
        self.assertIn("slice_plan", data)

    def test_generate_and_poll_job(self):
        payload = {
            "file_path": os.path.abspath(self.stl_path),
            "scaling": {"maintain_proportions": True, "target_height": 90.0},
            "material": {
                "name": "3 mm Plywood",
                "nominal_thickness": 3.0,
                "actual_thickness": 3.15,
                "laser_kerf": 0.12,
                "joint_clearance": 0.05,
            },
            "machine": {
                "name": "GRAVORA 150×150",
                "bed_width": 150.0,
                "bed_height": 150.0,
            },
            "add_labels": True,
        }
        gen_res = self.client.post("/api/generate", json=payload)
        self.assertEqual(gen_res.status_code, 200)
        job_id = gen_res.json()["job_id"]

        # Poll for completion
        max_retries = 30
        completed = False
        project_id = None

        for _ in range(max_retries):
            poll_res = self.client.get(f"/api/progress/{job_id}")
            self.assertEqual(poll_res.status_code, 200)
            status_data = poll_res.json()
            if status_data["status"] == "complete":
                completed = True
                project_id = status_data["project_id"]
                break
            time.sleep(0.3)

        self.assertTrue(completed, "Generation job timed out.")
        self.assertIsNotNone(project_id)

        # Retrieve project
        proj_res = self.client.get(f"/api/project/{project_id}")
        self.assertEqual(proj_res.status_code, 200)
        project = proj_res.json()
        self.assertGreater(len(project["pieces"]), 0)
        self.assertGreater(len(project["sheets"]), 0)

        # Retrieve first sheet SVG
        svg_res = self.client.get(f"/api/export/sheet/{project_id}/1")
        self.assertEqual(svg_res.status_code, 200)
        self.assertIn("<svg", svg_res.text)

        # Retrieve first sheet DXF
        dxf_res = self.client.get(f"/api/export/sheet/{project_id}/1/dxf")
        self.assertEqual(dxf_res.status_code, 200)

    def test_calibration_endpoint(self):
        res = self.client.post("/api/calibration", json={"base_thickness": 3.0})
        self.assertEqual(res.status_code, 200)
        self.assertIn("Slot Fit Calibration Comb", res.text)


if __name__ == "__main__":
    unittest.main()

