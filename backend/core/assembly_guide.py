"""
Assembly guide generator for GRAVORA Model Generator.
Generates step-by-step instructions, piece mating matrices, and printable HTML guides.
"""

from typing import List, Dict, Any, Optional
import os
from backend.models.project import ProjectData, AssemblyStep
from backend.core.slicer import Slice2D
from backend.core.joint_generator import JointInfo


class AssemblyGuideGenerator:
    """
    Analyzes piece connectivity and generates sequenced assembly instructions.
    """

    @classmethod
    def generate_steps(
        cls,
        pieces: List[Slice2D],
        joints: List[JointInfo],
    ) -> List[AssemblyStep]:
        if not pieces:
            return []

        # Find piece connectivity count
        piece_map = {p.piece_id: p for p in pieces}
        joint_neighbors: Dict[str, set] = {p.piece_id: set() for p in pieces}

        for j in joints:
            if j.slice_a_id in joint_neighbors and j.slice_b_id in joint_neighbors:
                joint_neighbors[j.slice_a_id].add(j.slice_b_id)
                joint_neighbors[j.slice_b_id].add(j.slice_a_id)

        # Sort pieces by connectivity (backbone/spine pieces have the most joints)
        ranked = sorted(pieces, key=lambda p: len(joint_neighbors[p.piece_id]), reverse=True)
        if not ranked:
            return []

        assembled_pieces = set()
        steps: List[AssemblyStep] = []
        step_num = 1

        # Step 1: Start with the most connected primary and cross piece
        spine_a = ranked[0]
        spine_b_id = next(iter(joint_neighbors[spine_a.piece_id]), None)

        if spine_b_id and spine_b_id in piece_map:
            spine_b = piece_map[spine_b_id]
            assembled_pieces.add(spine_a.piece_id)
            assembled_pieces.add(spine_b.piece_id)

            steps.append(AssemblyStep(
                step_number=step_num,
                title="Primary Backbone Assembly",
                description=(
                    f"Slide cross-rib {spine_b.piece_id} into central spine piece {spine_a.piece_id}. "
                    "Ensure half-lap slots seat completely until the top edges align flush."
                ),
                pieces_involved=[spine_a.piece_id, spine_b.piece_id],
                notes="This creates the structural core of the 3D model.",
            ))
            step_num += 1

        # Subsequent steps: Attach remaining pieces in waves
        remaining = [p for p in pieces if p.piece_id not in assembled_pieces]
        # Sort remaining: cross pieces first (B..), then outer primary pieces (A..)
        remaining.sort(key=lambda p: (0 if p.piece_id.startswith("B") else 1, p.slice_index))

        # Group remaining into batches of 2-3 pieces per step
        batch_size = 3
        for i in range(0, len(remaining), batch_size):
            batch = remaining[i:i + batch_size]
            batch_ids = [p.piece_id for p in batch]
            for pid in batch_ids:
                assembled_pieces.add(pid)

            steps.append(AssemblyStep(
                step_number=step_num,
                title=f"Insert Rib Set {step_num - 1} ({', '.join(batch_ids)})",
                description=(
                    f"Align and press pieces {', '.join(batch_ids)} into the mating slots on the assembly. "
                    "Apply gentle, even pressure along the slot axis to avoid wood splintering."
                ),
                pieces_involved=batch_ids,
                notes="Check that all intersecting tabs lock into their respective notches.",
            ))
            step_num += 1

        return steps

    @classmethod
    def generate_html_guide(
        cls,
        project_name: str,
        dims: Dict[str, float],
        material_name: str,
        pieces: List[Slice2D],
        joints: List[JointInfo],
        steps: List[AssemblyStep],
        file_path: Optional[str] = None,
    ) -> str:
        """
        Creates a printable, luxury GRAVORA-branded HTML assembly manual.
        """
        html = f"""<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="UTF-8">
<title>GRAVORA Assembly Manual • {project_name}</title>
<style>
  @import url('https://fonts.googleapis.com/css2?family=Cormorant+Garamond:wght@400;600;700&family=Inter:wght@300;400;500;600&display=swap');
  
  :root {{
    --warm-ivory: #F7F3EB;
    --walnut-brown: #754416;
    --charcoal: #29241F;
    --muted-brass: #B58A4A;
  }}
  
  body {{
    background-color: var(--warm-ivory);
    color: var(--charcoal);
    font-family: 'Inter', -apple-system, sans-serif;
    margin: 0;
    padding: 40px;
    line-height: 1.6;
  }}
  
  .container {{
    max-width: 850px;
    margin: 0 auto;
    background: #FFFFFF;
    padding: 48px;
    border-radius: 6px;
    box-shadow: 0 4px 20px rgba(41, 36, 31, 0.08);
    border: 1px solid rgba(181, 138, 74, 0.2);
  }}
  
  header {{
    border-bottom: 2px solid var(--muted-brass);
    padding-bottom: 24px;
    margin-bottom: 32px;
  }}
  
  .brand {{
    font-family: 'Cormorant Garamond', Georgia, serif;
    font-size: 28px;
    letter-spacing: 2px;
    color: var(--walnut-brown);
    font-weight: 700;
    text-transform: uppercase;
  }}
  
  .subhead {{
    font-size: 13px;
    color: #8C827A;
    letter-spacing: 1px;
    text-transform: uppercase;
    margin-top: 4px;
  }}
  
  .specs-grid {{
    display: grid;
    grid-template-columns: repeat(4, 1fr);
    gap: 16px;
    background: #FAF8F5;
    padding: 20px;
    border-radius: 4px;
    border-left: 4px solid var(--walnut-brown);
    margin-bottom: 36px;
  }}
  
  .spec-item {{
    font-size: 12px;
    color: #6E6861;
  }}
  
  .spec-value {{
    font-size: 16px;
    font-weight: 600;
    color: var(--charcoal);
    margin-top: 4px;
  }}
  
  h2 {{
    font-family: 'Cormorant Garamond', serif;
    font-size: 22px;
    color: var(--walnut-brown);
    border-bottom: 1px solid #EBE5DC;
    padding-bottom: 8px;
    margin-top: 36px;
  }}
  
  .step-card {{
    background: #FAF8F5;
    border: 1px solid #EAE3D9;
    border-radius: 6px;
    padding: 20px;
    margin-bottom: 20px;
  }}
  
  .step-header {{
    display: flex;
    justify-content: space-between;
    align-items: center;
    margin-bottom: 8px;
  }}
  
  .step-badge {{
    background: var(--walnut-brown);
    color: #FFFFFF;
    font-size: 11px;
    font-weight: 600;
    letter-spacing: 1px;
    padding: 4px 10px;
    border-radius: 3px;
    text-transform: uppercase;
  }}
  
  .step-title {{
    font-size: 15px;
    font-weight: 600;
    color: var(--charcoal);
  }}
  
  .pieces-tags {{
    margin-top: 12px;
  }}
  
  .piece-pill {{
    display: inline-block;
    background: #EDE6DC;
    color: var(--walnut-brown);
    font-size: 11px;
    font-weight: 600;
    padding: 2px 8px;
    border-radius: 3px;
    margin-right: 6px;
  }}
  
  .footer {{
    margin-top: 48px;
    text-align: center;
    font-size: 11px;
    color: #9C948B;
    border-top: 1px solid #EBE5DC;
    padding-top: 20px;
  }}
  
  @media print {{
    body {{ padding: 0; background: none; }}
    .container {{ box-shadow: none; border: none; padding: 20px; }}
  }}
</style>
</head>
<body>
  <div class="container">
    <header>
      <div class="brand">GRAVORA</div>
      <div class="subhead">Laser-Cut Assembly Kit Guide • {project_name}</div>
    </header>

    <div class="specs-grid">
      <div class="spec-item">Model Height<div class="spec-value">{dims.get('height', 150.0):.1f} mm</div></div>
      <div class="spec-item">Model Footprint<div class="spec-value">{dims.get('width', 0.0):.1f} × {dims.get('depth', 0.0):.1f} mm</div></div>
      <div class="spec-item">Total Pieces<div class="spec-value">{len(pieces)} pieces</div></div>
      <div class="spec-item">Material Profile<div class="spec-value">{material_name}</div></div>
    </div>

    <h2>Step-by-Step Assembly Instructions</h2>
"""

        for s in steps:
            pills = "".join(f'<span class="piece-pill">{pid}</span>' for pid in s.pieces_involved)
            html += f"""
    <div class="step-card">
      <div class="step-header">
        <span class="step-title">{s.title}</span>
        <span class="step-badge">Step {s.step_number:02d}</span>
      </div>
      <p>{s.description}</p>
      <div class="pieces-tags">Required Pieces: {pills}</div>
    </div>
"""

        html += f"""
    <h2>Piece Reference List</h2>
    <table style="width: 100%; border-collapse: collapse; font-size: 13px; margin-top: 16px;">
      <thead>
        <tr style="background: #F4EFEA; text-align: left;">
          <th style="padding: 8px; border: 1px solid #E0D9D0;">Piece ID</th>
          <th style="padding: 8px; border: 1px solid #E0D9D0;">Axis</th>
          <th style="padding: 8px; border: 1px solid #E0D9D0;">Dimensions (W × H)</th>
          <th style="padding: 8px; border: 1px solid #E0D9D0;">Interlocking Slots</th>
          <th style="padding: 8px; border: 1px solid #E0D9D0;">Sheet #</th>
        </tr>
      </thead>
      <tbody>
"""
        for p in pieces:
            sheet_no = f"Sheet {p.sheet_index:02d}" if hasattr(p, "sheet_index") and p.sheet_index else "-"
            slot_count = len(p.slots)
            html += f"""
        <tr>
          <td style="padding: 8px; border: 1px solid #E0D9D0; font-weight: 600; color: var(--walnut-brown);">{p.piece_id}</td>
          <td style="padding: 8px; border: 1px solid #E0D9D0;">{p.axis}</td>
          <td style="padding: 8px; border: 1px solid #E0D9D0;">{p.width} × {p.height} mm</td>
          <td style="padding: 8px; border: 1px solid #E0D9D0;">{slot_count} slots</td>
          <td style="padding: 8px; border: 1px solid #E0D9D0;">{sheet_no}</td>
        </tr>
"""

        html += """
      </tbody>
    </table>

    <div class="footer">
      Manufactured with GRAVORA Model Generator • Designed for 150 × 150 mm Laser Cutter Systems
    </div>
  </div>
</body>
</html>
"""
        if file_path:
            os.makedirs(os.path.dirname(os.path.abspath(file_path)), exist_ok=True)
            with open(file_path, "w", encoding="utf-8") as f:
                f.write(html)

        return html

