"""
FastAPI route definitions for GRAVORA Model Generator.
Provides endpoints for model import, geometric analysis, scaling, asynchronous generation jobs,
sheet previews, SVG/DXF export, and assembly manuals.
"""

from typing import Dict, Any, Optional
import os
import uuid
import threading
import shutil
import tempfile
from fastapi import APIRouter, UploadFile, File, Form, HTTPException, BackgroundTasks
from fastapi.responses import Response, FileResponse, JSONResponse
from pydantic import BaseModel

from backend.models.material import MaterialProfile
from backend.models.machine import MachineProfile
from backend.models.project import ScalingConfig, ProjectData, MeshInfo
from backend.core.mesh_loader import MeshLoader
from backend.core.scaler import MeshScaler
from backend.core.mesh_analyzer import MeshAnalyzer
from backend.core.orientation import OrientationOptimizer
from backend.core.slice_planner import SlicePlanner
from backend.core.calibration import CalibrationGenerator
from backend.core.dxf_exporter import DxfExporter
from backend.core.slicer import Slice2D
from backend.core.pipeline import ModelGeneratorPipeline

router = APIRouter(prefix="/api")

# In-memory storage for active jobs and finished projects
JOBS: Dict[str, Dict[str, Any]] = {}
PROJECTS: Dict[str, ProjectData] = {}
UPLOAD_DIR = os.path.join(tempfile.gettempdir(), "gravora_uploads")
os.makedirs(UPLOAD_DIR, exist_ok=True)


class GenerateRequest(BaseModel):
    file_path: str
    scaling: ScalingConfig = ScalingConfig()
    material: MaterialProfile = MaterialProfile.default_plywood_3mm()
    machine: MachineProfile = MachineProfile.default_gravora()
    add_labels: bool = False


class AnalyzeRequest(BaseModel):
    file_path: str
    scaling: ScalingConfig = ScalingConfig()
    material: MaterialProfile = MaterialProfile.default_plywood_3mm()
    machine: MachineProfile = MachineProfile.default_gravora()


class CalibrationRequest(BaseModel):
    base_thickness: float = 3.0
    slot_widths: Optional[list[float]] = None


@router.get("/health")
def health_check():
    return {
        "status": "ok",
        "service": "GRAVORA Geometry Engine",
        "version": "1.0.0",
        "brand": "GRAVORA",
    }


@router.post("/import")
def import_mesh(file: UploadFile = File(...)):
    """
    Uploads an STL or OBJ file, validates mesh geometry, and calculates physical dimensions.
    Executed in FastAPI threadpool to ensure non-blocking server performance.
    """
    ext = os.path.splitext(file.filename)[1].lower()
    if ext not in [".stl", ".obj"]:
        raise HTTPException(
            status_code=400,
            detail=f"Unsupported format '{ext}'. GRAVORA accepts STL and OBJ models.",
        )

    file_id = f"{uuid.uuid4().hex}_{file.filename}"
    saved_path = os.path.join(UPLOAD_DIR, file_id)

    with open(saved_path, "wb") as buffer:
        shutil.copyfileobj(file.file, buffer)

    try:
        mesh, mesh_info = MeshLoader.load(saved_path)
        mesh_info.file_name = file.filename
    except Exception as e:
        if os.path.exists(saved_path):
            os.remove(saved_path)
        raise HTTPException(status_code=422, detail=f"Mesh validation failed: {str(e)}")

    return {
        "success": True,
        "file_path": saved_path,
        "mesh_info": mesh_info.model_dump(),
    }


@router.post("/analyze")
def analyze_model(req: AnalyzeRequest):
    """
    Performs deep geometric analysis on the scaled model and recommends optimal slicing parameters.
    """
    if not os.path.exists(req.file_path):
        raise HTTPException(status_code=404, detail="Mesh file not found.")

    try:
        mesh, _ = MeshLoader.load(req.file_path)
        scaled_mesh, scaled_dims, _ = MeshScaler.scale(mesh, req.scaling)
        analysis = MeshAnalyzer.analyze(scaled_mesh, req.material)
        orientation_eval = OrientationOptimizer.evaluate(scaled_mesh, req.material, req.machine)
        plan = SlicePlanner.plan(
            mesh=scaled_mesh,
            material=req.material,
            machine=req.machine,
            primary_axis=orientation_eval["primary_axis"],
            cross_axis=orientation_eval["cross_axis"],
            target_count={
                "primary": analysis["primary_slice_count"],
                "cross": analysis["cross_slice_count"],
            },
        )

        return {
            "scaled_dimensions": scaled_dims.model_dump(),
            "analysis": analysis,
            "orientation": orientation_eval,
            "slice_plan": plan,
        }
    except Exception as e:
        raise HTTPException(status_code=500, detail=f"Analysis failed: {str(e)}")


def _run_generation_job(job_id: str, req: GenerateRequest):
    try:
        JOBS[job_id]["status"] = "running"
        JOBS[job_id]["progress"] = 5
        JOBS[job_id]["message"] = "Initializing geometry pipeline..."

        output_dir = os.path.join(UPLOAD_DIR, f"output_{job_id}")

        def progress_cb(step_id: str, pct: int, msg: str):
            JOBS[job_id]["status"] = step_id
            JOBS[job_id]["progress"] = pct
            JOBS[job_id]["message"] = msg

        project = ModelGeneratorPipeline.run(
            file_path=req.file_path,
            scaling=req.scaling,
            material=req.material,
            machine=req.machine,
            add_labels=req.add_labels,
            output_dir=output_dir,
            progress_cb=progress_cb,
        )

        project.export_settings["output_dir"] = output_dir

        PROJECTS[project.id] = project
        JOBS[job_id]["project_id"] = project.id
        JOBS[job_id]["status"] = "complete"
        JOBS[job_id]["progress"] = 100
        JOBS[job_id]["message"] = "Generation finished successfully."
    except Exception as e:
        JOBS[job_id]["status"] = "failed"
        JOBS[job_id]["progress"] = 0
        JOBS[job_id]["error"] = str(e)
        JOBS[job_id]["message"] = f"Generation failed: {str(e)}"


@router.post("/generate")
def start_generation(req: GenerateRequest):
    """
    Initiates asynchronous generation of laser-cut interlocking pieces.
    Returns a job_id for polling progress.
    """
    if not os.path.exists(req.file_path):
        raise HTTPException(status_code=404, detail="Source mesh file not found.")

    job_id = uuid.uuid4().hex[:12]
    JOBS[job_id] = {
        "job_id": job_id,
        "status": "queued",
        "progress": 0,
        "message": "Queued for generation...",
        "project_id": None,
        "error": None,
    }

    t = threading.Thread(target=_run_generation_job, args=(job_id, req), daemon=True)
    t.start()

    return {"job_id": job_id}


@router.get("/progress/{job_id}")
def get_progress(job_id: str):
    """
    Returns current generation progress and status message.
    """
    if job_id not in JOBS:
        raise HTTPException(status_code=404, detail="Job ID not found.")
    return JOBS[job_id]


@router.get("/project/{project_id}")
def get_project(project_id: str):
    """
    Retrieves full project data including piece geometries, nested sheets, and validation results.
    """
    if project_id not in PROJECTS:
        raise HTTPException(status_code=404, detail="Project not found.")
    return PROJECTS[project_id].model_dump()


@router.get("/export/sheet/{project_id}/{sheet_index}")
def get_sheet_svg(project_id: str, sheet_index: int):
    """
    Returns the real-world SVG for a specific 150x150 mm sheet.
    """
    if project_id not in PROJECTS:
        raise HTTPException(status_code=404, detail="Project not found.")

    proj = PROJECTS[project_id]
    for s in proj.sheets:
        if s.sheet_index == sheet_index:
            return Response(content=s.svg_content, media_type="image/svg+xml")

    raise HTTPException(status_code=404, detail=f"Sheet {sheet_index} not found.")


@router.get("/export/sheet/{project_id}/{sheet_index}/dxf")
def get_sheet_dxf(project_id: str, sheet_index: int):
    """
    Exports and downloads a specific sheet as an AutoCAD DXF file.
    """
    if project_id not in PROJECTS:
        raise HTTPException(status_code=404, detail="Project not found.")

    proj = PROJECTS[project_id]
    target_sheet = next((s for s in proj.sheets if s.sheet_index == sheet_index), None)
    if not target_sheet:
        raise HTTPException(status_code=404, detail=f"Sheet {sheet_index} not found.")

    out_dir = proj.export_settings.get("output_dir", tempfile.gettempdir())
    dxf_file = os.path.join(out_dir, f"GRAVORA_Sheet_{sheet_index:02d}.dxf")

    from shapely.geometry import Polygon
    pieces_dict = {}
    for p in proj.pieces:
        poly = Polygon(p.boundary_points, holes=p.holes_points if p.holes_points else None)
        s = Slice2D(
            piece_id=p.piece_id,
            axis=p.axis,
            slice_index=p.slice_index,
            coordinate=p.slice_coordinate,
            polygon=poly,
            bounds_2d=(0, 0, p.width, p.height),
        )
        pieces_dict[p.piece_id] = s

    DxfExporter.export_sheet_dxf(
        sheet=target_sheet,
        pieces_dict=pieces_dict,
        machine=proj.machine,
        add_labels=True,
        file_path=dxf_file,
    )

    return FileResponse(
        dxf_file,
        filename=f"GRAVORA_Sheet_{sheet_index:02d}.dxf",
        media_type="application/dxf",
    )


@router.get("/export/guide/{project_id}")
def get_assembly_guide_html(project_id: str):
    """
    Returns the HTML assembly manual.
    """
    if project_id not in PROJECTS:
        raise HTTPException(status_code=404, detail="Project not found.")

    proj = PROJECTS[project_id]
    out_dir = proj.export_settings.get("output_dir")
    if out_dir:
        guide_file = os.path.join(out_dir, "GRAVORA_Assembly_Guide.html")
        if os.path.exists(guide_file):
            return FileResponse(guide_file, media_type="text/html")

    raise HTTPException(status_code=404, detail="Assembly guide file not found.")


@router.post("/calibration")
def generate_calibration_sheet(req: CalibrationRequest):
    """
    Generates a slot-fit calibration comb SVG.
    """
    svg = CalibrationGenerator.generate_comb_svg(
        base_thickness=req.base_thickness,
        slot_widths=req.slot_widths,
    )
    return Response(content=svg, media_type="image/svg+xml")
