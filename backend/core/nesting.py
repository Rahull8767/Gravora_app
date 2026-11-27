"""
2D Sheet Nesting engine for GRAVORA Model Generator.
Packs interlocking pieces onto 150 mm x 150 mm laser sheets using
MaxRects / Shelf-pack bin-packing with 0° and 90° piece rotation.
"""

from typing import List, Dict, Any, Tuple, Optional
import numpy as np
from shapely.affinity import rotate, translate
from shapely.geometry import Polygon

from backend.models.machine import MachineProfile
from backend.models.project import SheetInfo
from backend.core.slicer import Slice2D


class PackedPiece:
    def __init__(
        self,
        piece: Slice2D,
        sheet_index: int,
        x: float,
        y: float,
        rotation: float,
        placed_polygon: Polygon,
    ):
        self.piece = piece
        self.sheet_index = sheet_index
        self.x = x
        self.y = y
        self.rotation = rotation
        self.placed_polygon = placed_polygon


class SheetNester:
    """
    Arranges 2D polygon pieces onto 150 x 150 mm laser bed sheets.
    """

    @classmethod
    def nest(
        cls,
        pieces: List[Slice2D],
        machine: MachineProfile,
    ) -> List[SheetInfo]:
        """
        Nests pieces onto multiple sheets.
        Returns list of SheetInfo objects.
        """
        if not pieces:
            return []

        usable_w = machine.usable_width
        usable_h = machine.usable_height
        margin = machine.margin
        spacing = machine.spacing

        # Sort pieces largest to smallest (Best Fit Decreasing)
        sorted_pieces = sorted(pieces, key=lambda p: (p.area, max(p.width, p.height)), reverse=True)

        sheets: List[List[PackedPiece]] = []
        # Free rectangles list for each sheet: list of (x, y, w, h)
        sheet_free_rects: List[List[Tuple[float, float, float, float]]] = []

        for piece in sorted_pieces:
            placed = False

            # Bounding box of original piece normalized so min_u=0, min_v=0
            p_bounds = piece.polygon.bounds
            p_w = p_bounds[2] - p_bounds[0]
            p_h = p_bounds[3] - p_bounds[1]

            # Try candidate orientations: 0° (w, h) and 90° (h, w)
            orientations = [(0.0, p_w, p_h)]
            if abs(p_w - p_h) > 0.5:
                orientations.append((90.0, p_h, p_w))

            # Try to place on existing sheets
            for s_idx, free_rects in enumerate(sheet_free_rects):
                best_fit = cls._find_best_placement(free_rects, orientations, spacing, usable_w, usable_h)
                if best_fit is not None:
                    rect_idx, rot, cand_w, cand_h, px, py = best_fit
                    placed_piece = cls._place_piece(piece, s_idx + 1, px, py, rot, margin)
                    sheets[s_idx].append(placed_piece)
                    cls._split_free_rect(free_rects, rect_idx, px, py, cand_w + spacing, cand_h + spacing)
                    placed = True
                    break

            # If not placed on existing sheets, open a new sheet
            if not placed:
                new_s_idx = len(sheets)
                new_free_rects = [(0.0, 0.0, usable_w, usable_h)]
                best_fit = cls._find_best_placement(new_free_rects, orientations, spacing, usable_w, usable_h)
                if best_fit is not None:
                    rect_idx, rot, cand_w, cand_h, px, py = best_fit
                    placed_piece = cls._place_piece(piece, new_s_idx + 1, px, py, rot, margin)
                    sheets.append([placed_piece])
                    cls._split_free_rect(new_free_rects, rect_idx, px, py, cand_w + spacing, cand_h + spacing)
                    sheet_free_rects.append(new_free_rects)
                else:
                    # Edge case: piece exceeds single usable area
                    placed_piece = cls._place_piece(piece, new_s_idx + 1, 0.0, 0.0, 0.0, margin)
                    sheets.append([placed_piece])
                    sheet_free_rects.append([])

        # Build SheetInfo results
        result_sheets: List[SheetInfo] = []
        for s_idx, packed_list in enumerate(sheets):
            total_used_area = sum(p.piece.area for p in packed_list)
            bed_area = machine.bed_width * machine.bed_height
            waste_pct = max(0.0, round(100.0 * (1.0 - (total_used_area / bed_area)), 1))

            piece_dicts = []
            piece_ids = []
            for pp in packed_list:
                pp.piece.sheet_index = s_idx + 1
                pp.piece.nesting_x = round(pp.x, 2)
                pp.piece.nesting_y = round(pp.y, 2)
                pp.piece.nesting_rotation = pp.rotation

                piece_ids.append(pp.piece.piece_id)
                piece_dicts.append({
                    "piece_id": pp.piece.piece_id,
                    "x": round(pp.x, 2),
                    "y": round(pp.y, 2),
                    "rotation": pp.rotation,
                    "width": pp.piece.width,
                    "height": pp.piece.height,
                    "area_mm2": pp.piece.area,
                })

            sheet_info = SheetInfo(
                sheet_index=s_idx + 1,
                width=machine.bed_width,
                height=machine.bed_height,
                piece_ids=piece_ids,
                pieces=piece_dicts,
                waste_percentage=waste_pct,
                used_area_mm2=round(total_used_area, 2),
            )
            result_sheets.append(sheet_info)

        return result_sheets

    @classmethod
    def _find_best_placement(
        cls,
        free_rects: List[Tuple[float, float, float, float]],
        orientations: List[Tuple[float, float, float]],
        spacing: float,
        usable_w: float,
        usable_h: float,
    ) -> Optional[Tuple[int, float, float, float, float, float]]:
        """
        Finds the tightest fitting free rectangle (Short Axis Fit / Best Area Fit).
        """
        best_score = float("inf")
        best_placement = None

        for r_idx, (rx, ry, rw, rh) in enumerate(free_rects):
            for rot, pw, ph in orientations:
                req_w = pw
                req_h = ph
                if req_w <= rw and req_h <= rh:
                    # Fits inside this free rectangle
                    rem_w = rw - req_w
                    rem_h = rh - req_h
                    score = min(rem_w, rem_h)  # Short axis fit heuristic
                    if score < best_score:
                        best_score = score
                        best_placement = (r_idx, rot, pw, ph, rx, ry)

        return best_placement

    @staticmethod
    def _split_free_rect(
        free_rects: List[Tuple[float, float, float, float]],
        rect_idx: int,
        px: float,
        py: float,
        used_w: float,
        used_h: float,
    ):
        """
        Guillotine split of the chosen free rectangle into remaining right and top sub-rectangles.
        """
        rx, ry, rw, rh = free_rects.pop(rect_idx)

        # Right remainder
        right_w = rw - used_w
        if right_w > 5.0:
            free_rects.append((rx + used_w, ry, right_w, rh))

        # Top remainder
        top_h = rh - used_h
        if top_h > 5.0:
            free_rects.append((rx, ry + used_h, used_w, top_h))

    @staticmethod
    def _place_piece(
        piece: Slice2D,
        sheet_index: int,
        x: float,
        y: float,
        rotation: float,
        margin: float,
    ) -> PackedPiece:
        poly = piece.polygon
        # 1. Normalize polygon to origin (0, 0)
        min_u, min_v, _, _ = poly.bounds
        normalized = translate(poly, xoff=-min_u, yoff=-min_v)

        # 2. Rotate if needed
        if rotation != 0.0:
            rotated = rotate(normalized, angle=rotation, origin=(0, 0))
            r_min_x, r_min_y, _, _ = rotated.bounds
            rotated = translate(rotated, xoff=-r_min_x, yoff=-r_min_y)
        else:
            rotated = normalized

        # 3. Position on sheet with margin
        final_x = x + margin
        final_y = y + margin
        placed = translate(rotated, xoff=final_x, yoff=final_y)

        return PackedPiece(
            piece=piece,
            sheet_index=sheet_index,
            x=final_x,
            y=final_y,
            rotation=rotation,
            placed_polygon=placed,
        )

