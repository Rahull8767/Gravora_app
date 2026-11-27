"""
Master end-to-end geometry orchestration pipeline for GRAVORA Model Generator.
Executes Mesh Loading -> Scaling -> Analysis -> Planning -> Slicing ->
Joint Generation -> Validation -> Nesting -> SVG/DXF Generation -> Assembly Guide.
"""

from typing import Dict, Any, Callable, Optional, List
import time
import os
import trimesh
from shapely.geometry import Polygon, MultiPolygon

from backend.models.material import MaterialProfile
from backend.models.machine import MachineProfile
from backend.models.project import (
    ProjectData,
    ScalingConfig,
    PieceInfo,
    SheetInfo,
    ValidationReport,
    JointSlot,
)
from backend.core.mesh_loader import MeshLoader
from backend.core.scaler import MeshScaler
from backend.core.mesh_analyzer import MeshAnalyzer
from backend.core.orientation import OrientationOptimizer
from backend.core.slice_planner import SlicePlanner
from backend.core.slicer import MeshSlicer, Slice2D
from backend.core.joint_generator import JointGenerator, JointInfo
from backend.core.validator import ModelValidator
from backend.core.nesting import SheetNester
from backend.core.svg_exporter import SvgExporter
from backend.core.dxf_exporter import DxfExporter
from backend.core.assembly_guide import AssemblyGuideGenerator


class ModelGeneratorPipeline:
    """
    Executes the full generation pipeline with progress callbacks.
    """

    @classmethod
    def run(
        cls,
        file_path: str,
        scaling: ScalingConfig,
        material: MaterialProfile,
        machine: MachineProfile,
        add_labels: bool = False,
        output_dir: Optional[str] = None,
        progress_cb: Optional[Callable[[str, int, str], None]] = None,
    ) -> ProjectData:
        def update_progress(step_id: str, pct: int, msg: str):
            if progress_cb:
                progress_cb(step_id, pct, msg)

        # Step 1: Load Mesh
        update_progress("loading_mesh", 10, "Loading and validating 3D mesh...")
        mesh, mesh_info = MeshLoader.load(file_path)

        # Step 2: Scale Model
        update_progress("scaling_model", 22, "Scaling model to target physical dimensions...")
        scaled_mesh, scaled_dims, scale_factor = MeshScaler.scale(mesh, scaling)

        # Step 3: Analyze Geometry
        update_progress("analyzing_geometry", 35, "Analyzing curvature and structural density...")
        analysis = MeshAnalyzer.analyze(scaled_mesh, material)

        # Step 4: Determine Best Orientation & Slice Plan
        update_progress("planning_slices", 45, "Calculating optimal slice count and spacing...")
        orientation_eval = OrientationOptimizer.evaluate(scaled_mesh, material, machine)
        
        slice_plan = SlicePlanner.plan(
            mesh=scaled_mesh,
            material=material,
            machine=machine,
            primary_axis=orientation_eval["primary_axis"],
            cross_axis=orientation_eval["cross_axis"],
            target_count={
                "primary": analysis["primary_slice_count"],
                "cross": analysis["cross_slice_count"],
            },
        )

        # Step 5: Slicing
        update_progress("generating_slices", 58, "Generating 2D cross-section slices...")
        primary_slices, cross_slices = MeshSlicer.slice_mesh(
            mesh=scaled_mesh,
            plan=slice_plan,
            material=material,
        )

        # Step 6: Interlocking Joints
        update_progress("creating_joints", 70, "Creating interlocking half-lap joints & chamfers...")
        joints, joint_warnings = JointGenerator.generate_joints(
            primary_slices=primary_slices,
            cross_slices=cross_slices,
            material=material,
        )

        all_slices = primary_slices + cross_slices

        # Filter out unconnectable orphan pieces with 0 slots (e.g. tiny 7mm floating edge chips)
        valid_connected_slices = [s for s in all_slices if len(s.slots) > 0]
        if valid_connected_slices:
            all_slices = valid_connected_slices

        # Step 7: Manufacturing Validation
        update_progress("validating_pieces", 82, "Validating laser manufacturability and structural integrity...")
        validation_report = ModelValidator.validate(
            pieces=all_slices,
            joints=joints,
            material=material,
            machine=machine,
        )

        # Step 8: Nesting onto 150x150 mm Sheets
        update_progress("nesting", 90, "Nesting pieces onto 150 × 150 mm laser sheets...")
        sheets = SheetNester.nest(
            pieces=all_slices,
            machine=machine,
        )
        validation_report.sheet_count = len(sheets)

        # Step 9: Export SVGs & Assembly Guide
        update_progress("preparing_svg", 96, "Generating production SVG files & assembly manual...")
        pieces_dict = {p.piece_id: p for p in all_slices}

        if output_dir:
            os.makedirs(output_dir, exist_ok=True)
            for sheet in sheets:
                svg_file = os.path.join(output_dir, f"GRAVORA_Model_Sheet_{sheet.sheet_index:02d}.svg")
                sheet_svg = SvgExporter.export_sheet_svg(
                    sheet=sheet,
                    pieces_dict=pieces_dict,
                    machine=machine,
                    add_labels=add_labels,
                    file_path=svg_file,
                )
                sheet.svg_content = sheet_svg
        else:
            for sheet in sheets:
                sheet.svg_content = SvgExporter.export_sheet_svg(
                    sheet=sheet,
                    pieces_dict=pieces_dict,
                    machine=machine,
                    add_labels=add_labels,
                )

        # Assembly steps
        assembly_steps = AssemblyGuideGenerator.generate_steps(all_slices, joints)
        if output_dir:
            guide_file = os.path.join(output_dir, "GRAVORA_Assembly_Guide.html")
            AssemblyGuideGenerator.generate_html_guide(
                project_name=mesh_info.file_name,
                dims={"width": scaled_dims.width, "height": scaled_dims.height, "depth": scaled_dims.depth},
                material_name=material.name,
                pieces=all_slices,
                joints=joints,
                steps=assembly_steps,
                file_path=guide_file,
            )

        # Assemble PieceInfo objects for project output
        piece_infos: List[PieceInfo] = []
        for s in all_slices:
            poly = s.polygon
            if isinstance(poly, MultiPolygon):
                valid_geoms = [g for g in poly.geoms if not g.is_empty]
                poly = max(valid_geoms, key=lambda g: g.area) if valid_geoms else poly

            boundary_pts = []
            holes_pts = []
            contour_3d = []

            if hasattr(poly, "exterior") and poly.exterior:
                boundary_pts = [[round(pt[0], 2), round(pt[1], 2)] for pt in poly.exterior.coords]
                # Project 2D contour to 3D space based on axis
                if s.axis == "X":
                    contour_3d = [[round(s.coordinate, 2), round(pt[0], 2), round(pt[1], 2)] for pt in poly.exterior.coords]
                elif s.axis == "Y":
                    contour_3d = [[round(pt[0], 2), round(s.coordinate, 2), round(pt[1], 2)] for pt in poly.exterior.coords]
                else:
                    contour_3d = [[round(pt[0], 2), round(pt[1], 2), round(s.coordinate, 2)] for pt in poly.exterior.coords]

            if hasattr(poly, "interiors"):
                for hole in poly.interiors:
                    holes_pts.append([[round(pt[0], 2), round(pt[1], 2)] for pt in hole.coords])

            svg_d = SvgExporter.polygon_to_svg_path(poly)

            slots_data = [
                JointSlot(
                    joint_id=sl["joint_id"],
                    mating_piece_id=sl["mating_piece_id"],
                    center_pos=sl["center_pos"],
                    depth=sl["depth"],
                    width=sl["width"],
                    is_top_slot=sl["is_top_slot"],
                    slot_start=sl["slot_start"],
                    slot_end=sl["slot_end"],
                )
                for sl in s.slots
            ]

            p_info = PieceInfo(
                piece_id=s.piece_id,
                axis=s.axis,
                slice_index=s.slice_index,
                slice_coordinate=s.coordinate,
                width=s.width,
                height=s.height,
                area_mm2=s.area,
                slots=slots_data,
                boundary_points=boundary_pts,
                holes_points=holes_pts,
                contour_3d=contour_3d,
                svg_d=svg_d,
                sheet_index=getattr(s, "sheet_index", None),
                nesting_x=getattr(s, "nesting_x", None),
                nesting_y=getattr(s, "nesting_y", None),
                nesting_rotation=getattr(s, "nesting_rotation", 0.0),
            )
            piece_infos.append(p_info)

        project_id = f"gravora_{int(time.time())}"
        project_name = os.path.splitext(mesh_info.file_name)[0]

        project = ProjectData(
            id=project_id,
            name=project_name,
            created_at=time.strftime("%Y-%m-%d %H:%M:%S"),
            mesh_info=mesh_info,
            scaling=scaling,
            scaled_dimensions=scaled_dims,
            material=material,
            machine=machine,
            pieces=piece_infos,
            sheets=sheets,
            validation=validation_report,
            assembly_steps=assembly_steps,
        )

        update_progress("complete", 100, f"Successfully generated {len(piece_infos)} pieces on {len(sheets)} sheets.")
        return project

