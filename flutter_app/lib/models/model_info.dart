class Dimensions3D {
  final double width;
  final double height;
  final double depth;

  const Dimensions3D({
    required this.width,
    required this.height,
    required this.depth,
  });

  factory Dimensions3D.fromJson(Map<String, dynamic> json) {
    return Dimensions3D(
      width: (json['width'] as num).toDouble(),
      height: (json['height'] as num).toDouble(),
      depth: (json['depth'] as num).toDouble(),
    );
  }

  Map<String, dynamic> toJson() => {
    'width': width,
    'height': height,
    'depth': depth,
  };
}

class MeshInfo {
  final String fileName;
  final String filePath;
  final int verticesCount;
  final int trianglesCount;
  final bool isWatertight;
  final String orientation;
  final Dimensions3D originalDimensions;
  final List<double> boundingBoxMin;
  final List<double> boundingBoxMax;
  final double volumeMm3;
  final double surfaceAreaMm2;
  final double complexityScore;
  final int thinRegionsCount;
  final String recommendedOrientation;
  final int estimatedSliceCount;
  final List<List<double>> previewVertices;
  final List<List<int>> previewFaces;

  const MeshInfo({
    required this.fileName,
    required this.filePath,
    required this.verticesCount,
    required this.trianglesCount,
    required this.isWatertight,
    required this.orientation,
    required this.originalDimensions,
    required this.boundingBoxMin,
    required this.boundingBoxMax,
    required this.volumeMm3,
    required this.surfaceAreaMm2,
    required this.complexityScore,
    required this.thinRegionsCount,
    required this.recommendedOrientation,
    required this.estimatedSliceCount,
    this.previewVertices = const [],
    this.previewFaces = const [],
  });

  factory MeshInfo.fromJson(Map<String, dynamic> json) {
    return MeshInfo(
      fileName: json['file_name'] ?? '',
      filePath: json['file_path'] ?? '',
      verticesCount: json['vertices_count'] ?? 0,
      trianglesCount: json['triangles_count'] ?? 0,
      isWatertight: json['is_watertight'] ?? false,
      orientation: json['orientation'] ?? 'Z-Up',
      originalDimensions: Dimensions3D.fromJson(json['original_dimensions'] ?? {'width': 0, 'height': 0, 'depth': 0}),
      boundingBoxMin: (json['bounding_box_min'] as List? ?? [0, 0, 0]).map((e) => (e as num).toDouble()).toList(),
      boundingBoxMax: (json['bounding_box_max'] as List? ?? [0, 0, 0]).map((e) => (e as num).toDouble()).toList(),
      volumeMm3: (json['volume_mm3'] as num? ?? 0).toDouble(),
      surfaceAreaMm2: (json['surface_area_mm2'] as num? ?? 0).toDouble(),
      complexityScore: (json['complexity_score'] as num? ?? 0.5).toDouble(),
      thinRegionsCount: json['thin_regions_count'] ?? 0,
      recommendedOrientation: json['recommended_orientation'] ?? 'vertical',
      estimatedSliceCount: json['estimated_slice_count'] ?? 24,
      previewVertices: (json['preview_vertices'] as List? ?? [])
          .map((v) => (v as List).map((c) => (c as num).toDouble()).toList())
          .toList(),
      previewFaces: (json['preview_faces'] as List? ?? [])
          .map((f) => (f as List).map((idx) => (idx as num).toInt()).toList())
          .toList(),
    );
  }
}

