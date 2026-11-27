class JointSlot {
  final String jointId;
  final String matingPieceId;
  final double centerPos;
  final double depth;
  final double width;
  final bool isTopSlot;
  final double slotStart;
  final double slotEnd;

  const JointSlot({
    required this.jointId,
    required this.matingPieceId,
    required this.centerPos,
    required this.depth,
    required this.width,
    required this.isTopSlot,
    required this.slotStart,
    required this.slotEnd,
  });

  factory JointSlot.fromJson(Map<String, dynamic> json) {
    return JointSlot(
      jointId: json['joint_id'] ?? '',
      matingPieceId: json['mating_piece_id'] ?? '',
      centerPos: (json['center_pos'] as num? ?? 0.0).toDouble(),
      depth: (json['depth'] as num? ?? 0.0).toDouble(),
      width: (json['width'] as num? ?? 0.0).toDouble(),
      isTopSlot: json['is_top_slot'] ?? false,
      slotStart: (json['slot_start'] as num? ?? 0.0).toDouble(),
      slotEnd: (json['slot_end'] as num? ?? 0.0).toDouble(),
    );
  }
}

class PieceInfo {
  final String pieceId;
  final String axis;
  final int sliceIndex;
  final double sliceCoordinate;
  final double width;
  final double height;
  final double areaMm2;
  final List<JointSlot> slots;
  final String svgD;
  final List<List<double>> boundaryPoints;
  final List<List<double>> contour3D;
  final int? sheetIndex;
  final double? nestingX;
  final double? nestingY;
  final double nestingRotation;

  const PieceInfo({
    required this.pieceId,
    required this.axis,
    required this.sliceIndex,
    required this.sliceCoordinate,
    required this.width,
    required this.height,
    required this.areaMm2,
    required this.slots,
    required this.svgD,
    this.boundaryPoints = const [],
    this.contour3D = const [],
    this.sheetIndex,
    this.nestingX,
    this.nestingY,
    this.nestingRotation = 0.0,
  });

  factory PieceInfo.fromJson(Map<String, dynamic> json) {
    return PieceInfo(
      pieceId: json['piece_id'] ?? '',
      axis: json['axis'] ?? '',
      sliceIndex: json['slice_index'] ?? 0,
      sliceCoordinate: (json['slice_coordinate'] as num? ?? 0.0).toDouble(),
      width: (json['width'] as num? ?? 0.0).toDouble(),
      height: (json['height'] as num? ?? 0.0).toDouble(),
      areaMm2: (json['area_mm2'] as num? ?? 0.0).toDouble(),
      slots: (json['slots'] as List? ?? [])
          .map((e) => JointSlot.fromJson(e))
          .toList(),
      svgD: json['svg_d'] ?? '',
      boundaryPoints: (json['boundary_points'] as List? ?? [])
          .map((pt) => (pt as List).map((c) => (c as num).toDouble()).toList())
          .toList(),
      contour3D: (json['contour_3d'] as List? ?? [])
          .map((pt) => (pt as List).map((c) => (c as num).toDouble()).toList())
          .toList(),
      sheetIndex: json['sheet_index'],
      nestingX: (json['nesting_x'] as num?)?.toDouble(),
      nestingY: (json['nesting_y'] as num?)?.toDouble(),
      nestingRotation: (json['nesting_rotation'] as num? ?? 0.0).toDouble(),
    );
  }
}

