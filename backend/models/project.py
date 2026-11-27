"""
Project and geometry data models for GRAVORA Model Generator.
"""

from typing import List, Dict, Optional, Tuple, Any
from pydantic import BaseModel, Field
from backend.models.material import MaterialProfile
from backend.models.machine import MachineProfile


class Dimensions3D(BaseModel):
    width: float = Field(..., description="X dimension in mm")
    height: float = Field(..., description="Z dimension in mm (model height)")
    depth: float = Field(..., description="Y dimension in mm")


class MeshInfo(BaseModel):
    file_name: str
    file_path: str
    vertices_count: int
    triangles_count: int
    is_watertight: bool
    orientation: str = "Z-Up"
    original_dimensions: Dimensions3D
    bounding_box_min: List[float]
    bounding_box_max: List[float]
    volume_mm3: float
    surface_area_mm2: float
    complexity_score: float = 0.5
    thin_regions_count: int = 0
    recommended_orientation: str = "vertical"
    estimated_slice_count: int = 24
    preview_vertices: List[List[float]] = []
    preview_faces: List[List[int]] = []


class ScalingConfig(BaseModel):
    maintain_proportions: bool = True
    target_height: Optional[float] = 150.0
    target_width: Optional[float] = None
    target_depth: Optional[float] = None


class JointSlot(BaseModel):
    joint_id: str
    mating_piece_id: str
    center_pos: float  # coordinate along the slice edge/line
    depth: float
    width: float
    is_top_slot: bool  # True if slot cuts from top, False if from bottom
    slot_start: float
    slot_end: float


class PieceInfo(BaseModel):
    piece_id: str  # e.g. "X01", "Y03"
    axis: str  # "X" or "Y" or "Z"
    slice_index: int
    slice_coordinate: float  # world coord of the slicing plane
    width: float
    height: float
    area_mm2: float
    slots: List[JointSlot] = []
    # 2D geometry (points of outer boundary and optional holes)
    boundary_points: List[List[float]] = []
    holes_points: List[List[List[float]]] = []
    contour_3d: List[List[float]] = []
    svg_d: str = ""
    sheet_index: Optional[int] = None
    nesting_x: Optional[float] = None
    nesting_y: Optional[float] = None
    nesting_rotation: float = 0.0  # degrees


class SheetInfo(BaseModel):
    sheet_index: int
    width: float = 150.0
    height: float = 150.0
    piece_ids: List[str] = []
    pieces: List[Dict[str, Any]] = []
    svg_content: str = ""
    waste_percentage: float = 0.0
    used_area_mm2: float = 0.0


class ValidationItem(BaseModel):
    type: str  # "warning" or "error" or "info"
    code: str
    message: str
    piece_id: Optional[str] = None


class ValidationReport(BaseModel):
    is_valid: bool
    piece_count: int
    sheet_count: int
    items: List[ValidationItem] = []
    warnings: List[str] = []
    errors: List[str] = []


class AssemblyStep(BaseModel):
    step_number: int
    title: str
    description: str
    pieces_involved: List[str]
    notes: Optional[str] = None


class ProjectData(BaseModel):
    id: str
    name: str
    created_at: str
    mesh_info: Optional[MeshInfo] = None
    scaling: ScalingConfig = ScalingConfig()
    scaled_dimensions: Optional[Dimensions3D] = None
    material: MaterialProfile = MaterialProfile.default_plywood_3mm()
    machine: MachineProfile = MachineProfile.default_gravora()
    pieces: List[PieceInfo] = []
    sheets: List[SheetInfo] = []
    validation: Optional[ValidationReport] = None
    assembly_steps: List[AssemblyStep] = []
    export_settings: Dict[str, Any] = Field(default_factory=dict)

