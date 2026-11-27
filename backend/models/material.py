"""
Material profile configuration for GRAVORA Model Generator.
Accounts for nominal thickness, actual measured thickness, laser kerf,
and assembly clearances.
"""

from pydantic import BaseModel, Field


class MaterialProfile(BaseModel):
    name: str = Field(default="3 mm Plywood", description="Material name")
    nominal_thickness: float = Field(default=3.0, description="Nominal thickness in mm")
    actual_thickness: float = Field(default=3.15, description="Actual measured thickness in mm")
    laser_kerf: float = Field(default=0.12, description="Laser beam kerf width in mm")
    joint_clearance: float = Field(default=0.05, description="Mechanical joint clearance in mm")
    
    # Advanced manufacturing thresholds
    min_piece_width: float = Field(default=3.0, description="Minimum allowable piece neck width in mm")
    min_slot_width: float = Field(default=2.5, description="Minimum allowable slot width in mm")
    min_structural_thickness: float = Field(default=2.8, description="Minimum remaining material around a joint in mm")
    lead_in_chamfer: float = Field(default=0.5, description="Chamfer length at slot entrance for easy assembly in mm")

    @property
    def slot_width(self) -> float:
        """
        Calculates effective slot width based on actual thickness,
        laser kerf, and joint clearance.
        Formula: actual_thickness + laser_kerf + joint_clearance
        """
        return round(self.actual_thickness + self.laser_kerf + self.joint_clearance, 3)

    @classmethod
    def default_plywood_3mm(cls) -> "MaterialProfile":
        return cls(
            name="3 mm Plywood",
            nominal_thickness=3.0,
            actual_thickness=3.15,
            laser_kerf=0.12,
            joint_clearance=0.05,
            min_piece_width=3.0,
            min_structural_thickness=2.8,
            lead_in_chamfer=0.5,
        )

    @classmethod
    def default_plywood_4mm(cls) -> "MaterialProfile":
        return cls(
            name="4 mm Plywood",
            nominal_thickness=4.0,
            actual_thickness=4.10,
            laser_kerf=0.14,
            joint_clearance=0.06,
            min_piece_width=3.5,
            min_structural_thickness=3.2,
            lead_in_chamfer=0.6,
        )

    @classmethod
    def default_mdf_3mm(cls) -> "MaterialProfile":
        return cls(
            name="3 mm MDF",
            nominal_thickness=3.0,
            actual_thickness=3.05,
            laser_kerf=0.10,
            joint_clearance=0.04,
            min_piece_width=3.2,
            min_structural_thickness=3.0,
            lead_in_chamfer=0.5,
        )

