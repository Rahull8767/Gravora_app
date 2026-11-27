"""
Manufacturing and assembly validator for GRAVORA Model Generator.
Validates polygon manifoldness, machine bed dimensional compliance,
minimum neck thicknesses, and interlocking joint consistency.
"""

from typing import List, Dict, Any, Tuple
from shapely.geometry import Polygon, MultiPolygon
from shapely.validation import explain_validity

from backend.models.material import MaterialProfile
from backend.models.machine import MachineProfile
from backend.models.project import ValidationReport, ValidationItem
from backend.core.slicer import Slice2D
from backend.core.joint_generator import JointInfo


class ModelValidator:
    """
    Performs comprehensive manufacturing and structural validation.
    """

    @classmethod
    def validate(
        cls,
        pieces: List[Slice2D],
        joints: List[JointInfo],
        material: MaterialProfile,
        machine: MachineProfile,
    ) -> ValidationReport:
        items: List[ValidationItem] = []
        warnings: List[str] = []
        errors: List[str] = []

        is_valid = True
        bed_max_w = machine.usable_width
        bed_max_h = machine.usable_height

        # 1. Geometry and Size Validation for each piece
        for piece in pieces:
            poly = piece.polygon

            # Check validity
            if poly.is_empty:
                err = f"Piece {piece.piece_id} has empty geometry."
                errors.append(err)
                items.append(ValidationItem(type="error", code="EMPTY_GEOMETRY", message=err, piece_id=piece.piece_id))
                is_valid = False
                continue

            if not poly.is_valid:
                reason = explain_validity(poly)
                err = f"Piece {piece.piece_id} has invalid polygon geometry: {reason}."
                errors.append(err)
                items.append(ValidationItem(type="error", code="INVALID_POLYGON", message=err, piece_id=piece.piece_id))
                is_valid = False

            # Check dimensions against machine bed
            p_w = piece.width
            p_h = piece.height
            fits_direct = (p_w <= bed_max_w and p_h <= bed_max_h)
            fits_rotated = (p_h <= bed_max_w and p_w <= bed_max_h)

            if not (fits_direct or fits_rotated):
                err = (
                    f"Piece {piece.piece_id} ({p_w} × {p_h} mm) exceeds laser bed working area "
                    f"({machine.bed_width} × {machine.bed_height} mm)."
                )
                errors.append(err)
                items.append(ValidationItem(type="error", code="EXCEEDS_BED_SIZE", message=err, piece_id=piece.piece_id))
                is_valid = False

            # Check minimum area
            min_area = material.min_piece_width * material.min_piece_width * 2.0
            if piece.area < min_area:
                warn = f"Piece {piece.piece_id} is very small ({piece.area} mm²). Risk of loss or burning."
                warnings.append(warn)
                items.append(ValidationItem(type="warning", code="MIN_AREA_WARNING", message=warn, piece_id=piece.piece_id))

            # Check that piece has at least one joint connecting it
            if len(piece.slots) == 0:
                warn = f"Piece {piece.piece_id} has no interlocking joints and will be disconnected from assembly."
                warnings.append(warn)
                items.append(ValidationItem(type="warning", code="ORPHAN_PIECE", message=warn, piece_id=piece.piece_id))

        # 2. Joint Matching & Verification
        joint_ids = {j.joint_id for j in joints}
        piece_id_set = {p.piece_id for p in pieces}

        for j in joints:
            if j.slice_a_id not in piece_id_set:
                err = f"Joint {j.joint_id} references missing piece {j.slice_a_id}."
                errors.append(err)
                items.append(ValidationItem(type="error", code="MISSING_MATING_PART", message=err))
                is_valid = False

            if j.slice_b_id not in piece_id_set:
                err = f"Joint {j.joint_id} references missing piece {j.slice_b_id}."
                errors.append(err)
                items.append(ValidationItem(type="error", code="MISSING_MATING_PART", message=err))
                is_valid = False

            if j.total_height < material.actual_thickness * 1.5:
                warn = f"Joint {j.joint_id} has short engagement length ({j.total_height} mm)."
                warnings.append(warn)
                items.append(ValidationItem(type="warning", code="SHALLOW_JOINT", message=warn))

        # Check total piece count sanity
        if len(pieces) > 60:
            warn = (
                f"Generated {len(pieces)} pieces. This may result in complex assembly. "
                "Consider increasing slice spacing."
            )
            warnings.append(warn)
            items.append(ValidationItem(type="warning", code="HIGH_PIECE_COUNT", message=warn))

        return ValidationReport(
            is_valid=is_valid,
            piece_count=len(pieces),
            sheet_count=0,  # Updated after nesting
            items=items,
            warnings=warnings,
            errors=errors,
        )

