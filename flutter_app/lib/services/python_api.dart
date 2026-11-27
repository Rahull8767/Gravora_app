import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/model_info.dart';
import '../models/material_profile.dart';
import '../models/machine_profile.dart';
import '../models/project.dart';

class PythonApiService {
  static const String baseUrl = 'http://127.0.0.1:8765/api';

  static Future<bool> checkHealth() async {
    try {
      final res = await http.get(Uri.parse('$baseUrl/health')).timeout(
            const Duration(seconds: 2),
          );
      return res.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  static Future<Map<String, dynamic>> importMesh(String filePath) async {
    final uri = Uri.parse('$baseUrl/import');
    final req = http.MultipartRequest('POST', uri);
    req.files.add(await http.MultipartFile.fromPath('file', filePath));

    final streamedRes = await req.send();
    final res = await http.Response.fromStream(streamedRes);

    if (res.statusCode != 200) {
      final err = jsonDecode(res.body)['detail'] ?? 'Import failed';
      throw Exception(err);
    }

    final data = jsonDecode(res.body);
    return {
      'file_path': data['file_path'],
      'mesh_info': MeshInfo.fromJson(data['mesh_info']),
    };
  }

  static Future<Map<String, dynamic>> analyzeModel({
    required String filePath,
    required double targetHeight,
    required bool maintainProportions,
    required MaterialProfile material,
    required MachineProfile machine,
  }) async {
    final uri = Uri.parse('$baseUrl/analyze');
    final body = jsonEncode({
      'file_path': filePath,
      'scaling': {
        'maintain_proportions': maintainProportions,
        'target_height': targetHeight,
      },
      'material': material.toJson(),
      'machine': machine.toJson(),
    });

    final res = await http.post(
      uri,
      headers: {'Content-Type': 'application/json'},
      body: body,
    );

    if (res.statusCode != 200) {
      throw Exception(jsonDecode(res.body)['detail'] ?? 'Analysis failed');
    }

    return jsonDecode(res.body);
  }

  static Future<String> startGeneration({
    required String filePath,
    required double targetHeight,
    required bool maintainProportions,
    required MaterialProfile material,
    required MachineProfile machine,
    required bool addLabels,
  }) async {
    final uri = Uri.parse('$baseUrl/generate');
    final body = jsonEncode({
      'file_path': filePath,
      'scaling': {
        'maintain_proportions': maintainProportions,
        'target_height': targetHeight,
      },
      'material': material.toJson(),
      'machine': machine.toJson(),
      'add_labels': addLabels,
    });

    final res = await http.post(
      uri,
      headers: {'Content-Type': 'application/json'},
      body: body,
    );

    if (res.statusCode != 200) {
      throw Exception(jsonDecode(res.body)['detail'] ?? 'Generation failed');
    }

    final data = jsonDecode(res.body);
    return data['job_id'];
  }

  static Future<Map<String, dynamic>> pollProgress(String jobId) async {
    final uri = Uri.parse('$baseUrl/progress/$jobId');
    final res = await http.get(uri);
    if (res.statusCode != 200) {
      throw Exception('Failed to poll job status');
    }
    return jsonDecode(res.body);
  }

  static Future<ProjectData> getProject(String projectId) async {
    final uri = Uri.parse('$baseUrl/project/$projectId');
    final res = await http.get(uri);
    if (res.statusCode != 200) {
      throw Exception('Failed to retrieve project');
    }
    return ProjectData.fromJson(jsonDecode(res.body));
  }

  static String getSheetSvgUrl(String projectId, int sheetIndex) {
    return '$baseUrl/export/sheet/$projectId/$sheetIndex';
  }

  static String getAssemblyGuideUrl(String projectId) {
    return '$baseUrl/export/guide/$projectId';
  }

  static Future<String> generateCalibrationComb(double thickness) async {
    final uri = Uri.parse('$baseUrl/calibration');
    final res = await http.post(
      uri,
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'base_thickness': thickness}),
    );
    if (res.statusCode != 200) {
      throw Exception('Failed to generate calibration comb');
    }
    return res.body;
  }
}

