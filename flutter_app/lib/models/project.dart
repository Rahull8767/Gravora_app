import 'model_info.dart';
import 'material_profile.dart';
import 'machine_profile.dart';
import 'generated_piece.dart';

class SheetInfo {
  final int sheetIndex;
  final double width;
  final double height;
  final List<String> pieceIds;
  final List<Map<String, dynamic>> pieces;
  final String svgContent;
  final double wastePercentage;
  final double usedAreaMm2;

  const SheetInfo({
    required this.sheetIndex,
    required this.width,
    required this.height,
    required this.pieceIds,
    required this.pieces,
    required this.svgContent,
    required this.wastePercentage,
    required this.usedAreaMm2,
  });

  factory SheetInfo.fromJson(Map<String, dynamic> json) {
    return SheetInfo(
      sheetIndex: json['sheet_index'] ?? 1,
      width: (json['width'] as num? ?? 150.0).toDouble(),
      height: (json['height'] as num? ?? 150.0).toDouble(),
      pieceIds: (json['piece_ids'] as List? ?? []).map((e) => e.toString()).toList(),
      pieces: (json['pieces'] as List? ?? []).map((e) => Map<String, dynamic>.from(e)).toList(),
      svgContent: json['svg_content'] ?? '',
      wastePercentage: (json['waste_percentage'] as num? ?? 0.0).toDouble(),
      usedAreaMm2: (json['used_area_mm2'] as num? ?? 0.0).toDouble(),
    );
  }
}

class ValidationReport {
  final bool isValid;
  final int pieceCount;
  final int sheetCount;
  final List<String> warnings;
  final List<String> errors;

  const ValidationReport({
    required this.isValid,
    required this.pieceCount,
    required this.sheetCount,
    required this.warnings,
    required this.errors,
  });

  factory ValidationReport.fromJson(Map<String, dynamic> json) {
    return ValidationReport(
      isValid: json['is_valid'] ?? true,
      pieceCount: json['piece_count'] ?? 0,
      sheetCount: json['sheet_count'] ?? 0,
      warnings: (json['warnings'] as List? ?? []).map((e) => e.toString()).toList(),
      errors: (json['errors'] as List? ?? []).map((e) => e.toString()).toList(),
    );
  }
}

class AssemblyStep {
  final int stepNumber;
  final String title;
  final String description;
  final List<String> piecesInvolved;
  final String? notes;

  const AssemblyStep({
    required this.stepNumber,
    required this.title,
    required this.description,
    required this.piecesInvolved,
    this.notes,
  });

  factory AssemblyStep.fromJson(Map<String, dynamic> json) {
    return AssemblyStep(
      stepNumber: json['step_number'] ?? 1,
      title: json['title'] ?? '',
      description: json['description'] ?? '',
      piecesInvolved: (json['pieces_involved'] as List? ?? []).map((e) => e.toString()).toList(),
      notes: json['notes'],
    );
  }
}

class ProjectData {
  final String id;
  final String name;
  final String createdAt;
  final MeshInfo? meshInfo;
  final Dimensions3D? scaledDimensions;
  final MaterialProfile material;
  final MachineProfile machine;
  final List<PieceInfo> pieces;
  final List<SheetInfo> sheets;
  final ValidationReport? validation;
  final List<AssemblyStep> assemblySteps;
  final Map<String, dynamic> exportSettings;

  const ProjectData({
    required this.id,
    required this.name,
    required this.createdAt,
    this.meshInfo,
    this.scaledDimensions,
    required this.material,
    required this.machine,
    required this.pieces,
    required this.sheets,
    this.validation,
    required this.assemblySteps,
    required this.exportSettings,
  });

  factory ProjectData.fromJson(Map<String, dynamic> json) {
    return ProjectData(
      id: json['id'] ?? '',
      name: json['name'] ?? '',
      createdAt: json['created_at'] ?? '',
      meshInfo: json['mesh_info'] != null ? MeshInfo.fromJson(json['mesh_info']) : null,
      scaledDimensions: json['scaled_dimensions'] != null
          ? Dimensions3D.fromJson(json['scaled_dimensions'])
          : null,
      material: MaterialProfile.fromJson(json['material'] ?? {}),
      machine: MachineProfile.fromJson(json['machine'] ?? {}),
      pieces: (json['pieces'] as List? ?? [])
          .map((e) => PieceInfo.fromJson(e))
          .toList(),
      sheets: (json['sheets'] as List? ?? [])
          .map((e) => SheetInfo.fromJson(e))
          .toList(),
      validation: json['validation'] != null
          ? ValidationReport.fromJson(json['validation'])
          : null,
      assemblySteps: (json['assembly_steps'] as List? ?? [])
          .map((e) => AssemblyStep.fromJson(e))
          .toList(),
      exportSettings: json['export_settings'] ?? {},
    );
  }
}

