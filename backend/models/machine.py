"""
Laser bed machine profile for GRAVORA Model Generator.
Default working area: 150 mm x 150 mm.
"""

from pydantic import BaseModel, Field


class MachineProfile(BaseModel):
    name: str = Field(default="GRAVORA 150×150", description="Machine profile name")
    bed_width: float = Field(default=150.0, description="Laser bed usable width in mm")
    bed_height: float = Field(default=150.0, description="Laser bed usable height in mm")
    margin: float = Field(default=3.0, description="Safety margin from sheet perimeter in mm")
    spacing: float = Field(default=2.5, description="Minimum spacing between nested pieces in mm")

    @property
    def usable_width(self) -> float:
        return max(0.0, self.bed_width - 2 * self.margin)

    @property
    def usable_height(self) -> float:
        return max(0.0, self.bed_height - 2 * self.margin)

    @classmethod
    def default_gravora(cls) -> "MachineProfile":
        return cls(
            name="GRAVORA 150×150",
            bed_width=150.0,
            bed_height=150.0,
            margin=3.0,
            spacing=2.5,
        )

