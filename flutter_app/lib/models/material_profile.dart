class MaterialProfile {
  String name;
  double nominalThickness;
  double actualThickness;
  double laserKerf;
  double jointClearance;
  double minPieceWidth;
  double minSlotWidth;
  double minStructuralThickness;
  double leadInChamfer;

  MaterialProfile({
    this.name = '3 mm Plywood',
    this.nominalThickness = 3.0,
    this.actualThickness = 3.15,
    this.laserKerf = 0.12,
    this.jointClearance = 0.05,
    this.minPieceWidth = 3.0,
    this.minSlotWidth = 2.5,
    this.minStructuralThickness = 2.8,
    this.leadInChamfer = 0.5,
  });

  double get slotWidth => double.parse(
      (actualThickness + laserKerf + jointClearance).toStringAsFixed(3));

  factory MaterialProfile.fromJson(Map<String, dynamic> json) {
    return MaterialProfile(
      name: json['name'] ?? '3 mm Plywood',
      nominalThickness: (json['nominal_thickness'] as num? ?? 3.0).toDouble(),
      actualThickness: (json['actual_thickness'] as num? ?? 3.15).toDouble(),
      laserKerf: (json['laser_kerf'] as num? ?? 0.12).toDouble(),
      jointClearance: (json['joint_clearance'] as num? ?? 0.05).toDouble(),
      minPieceWidth: (json['min_piece_width'] as num? ?? 3.0).toDouble(),
      minSlotWidth: (json['min_slot_width'] as num? ?? 2.5).toDouble(),
      minStructuralThickness:
          (json['min_structural_thickness'] as num? ?? 2.8).toDouble(),
      leadInChamfer: (json['lead_in_chamfer'] as num? ?? 0.5).toDouble(),
    );
  }

  Map<String, dynamic> toJson() => {
        'name': name,
        'nominal_thickness': nominalThickness,
        'actual_thickness': actualThickness,
        'laser_kerf': laserKerf,
        'joint_clearance': jointClearance,
        'min_piece_width': minPieceWidth,
        'min_slot_width': minSlotWidth,
        'min_structural_thickness': minStructuralThickness,
        'lead_in_chamfer': leadInChamfer,
      };

  static List<MaterialProfile> get presets => [
        MaterialProfile(
          name: '3 mm Plywood',
          nominalThickness: 3.0,
          actualThickness: 3.15,
          laserKerf: 0.12,
          jointClearance: 0.05,
          minPieceWidth: 3.0,
          minStructuralThickness: 2.8,
        ),
        MaterialProfile(
          name: '4 mm Plywood',
          nominalThickness: 4.0,
          actualThickness: 4.10,
          laserKerf: 0.14,
          jointClearance: 0.06,
          minPieceWidth: 3.5,
          minStructuralThickness: 3.2,
        ),
        MaterialProfile(
          name: '3 mm MDF',
          nominalThickness: 3.0,
          actualThickness: 3.05,
          laserKerf: 0.10,
          jointClearance: 0.04,
          minPieceWidth: 3.2,
          minStructuralThickness: 3.0,
        ),
      ];
}

