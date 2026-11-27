import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:file_picker/file_picker.dart';
import 'package:http/http.dart' as http;

import '../core/theme/gravora_theme.dart';
import '../models/model_info.dart';
import '../models/material_profile.dart';
import '../models/machine_profile.dart';
import '../models/generated_piece.dart';
import '../models/project.dart';
import '../services/python_api.dart';
import '../widgets/gravora_header.dart';
import '../widgets/model_3d_viewer.dart';
import '../widgets/dimension_input.dart';
import '../widgets/progress_panel.dart';
import '../widgets/piece_card.dart';
import '../widgets/piece_silhouette.dart';
import '../widgets/sheet_preview.dart';
import 'calibration_dialog.dart';

class MainScreen extends StatefulWidget {
  const MainScreen({super.key});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> with SingleTickerProviderStateMixin {
  int _currentStep = 0;
  bool _isBackendOnline = false;

  // Model & Pipeline State
  String? _loadedFilePath;
  MeshInfo? _meshInfo;
  double _targetHeight = 100.0;
  double _targetWidth = 50.0;
  double _targetDepth = 75.0;
  bool _maintainProportions = true;

  MaterialProfile _material = MaterialProfile.presets.first;
  final MachineProfile _machine = MachineProfile();
  bool _addLabels = true;
  bool _showAdvancedMaterial = false;

  // Analysis State
  Map<String, dynamic>? _analysisData;
  bool _isAnalyzing = false;

  // Generation State
  int _generationProgress = 0;
  String _generationStatus = '';
  String _generationMessage = '';
  ProjectData? _generatedProject;

  // Preview Tabs
  late TabController _previewTabController;
  int _selectedSheetIndex = 1;
  PieceInfo? _selectedPiece;

  @override
  void initState() {
    super.initState();
    _previewTabController = TabController(length: 3, vsync: this);
    _checkBackendStatus();
  }

  @override
  void dispose() {
    _previewTabController.dispose();
    super.dispose();
  }

  Future<void> _checkBackendStatus() async {
    final online = await PythonApiService.checkHealth();
    if (mounted) {
      setState(() => _isBackendOnline = online);
    }
  }

  Future<void> _pickModelFile() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['stl', 'obj'],
      dialogTitle: 'Select 3D Model for Laser Slicing',
    );

    if (result != null && result.files.single.path != null) {
      await _importFile(result.files.single.path!);
    }
  }

  Future<void> _loadSampleLion() async {
    // Look for generated sample lion in sample_models directory
    final possiblePaths = [
      '../sample_models/lion.stl',
      'sample_models/lion.stl',
      'D:/studioProject/Gravora_app/sample_models/lion.stl',
    ];

    String? foundPath;
    for (final p in possiblePaths) {
      if (File(p).existsSync()) {
        foundPath = File(p).absolute.path;
        break;
      }
    }

    if (foundPath != null) {
      await _importFile(foundPath);
    } else {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Sample model not found. Please click "Import 3D Model".')),
        );
      }
    }
  }

  Future<void> _importFile(String path) async {
    setState(() => _isAnalyzing = true);

    // Show immediate modal HUD so the user gets instant visual confirmation
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => Center(
        child: Container(
          width: 320,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
          decoration: BoxDecoration(
            color: GravoraTheme.surfaceWhite,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: GravoraTheme.mutedBrass.withOpacity(0.4), width: 1.5),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.12),
                blurRadius: 20,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(
                width: 38,
                height: 38,
                child: CircularProgressIndicator(
                  strokeWidth: 3.0,
                  valueColor: AlwaysStoppedAnimation<Color>(GravoraTheme.walnutBrown),
                ),
              ),
              const SizedBox(height: 18),
              Text(
                'Importing 3D Mesh',
                style: GoogleFonts.cormorantGaramond(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: GravoraTheme.walnutBrown,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Validating geometry & preparing 3D preview...',
                style: GoogleFonts.inter(fontSize: 12, color: GravoraTheme.textMuted),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );

    try {
      final res = await PythonApiService.importMesh(path);
      final meshInfo = res['mesh_info'] as MeshInfo;
      if (mounted) {
        Navigator.of(context, rootNavigator: true).pop();
      }
      setState(() {
        _loadedFilePath = res['file_path'];
        _meshInfo = meshInfo;
        _targetHeight = 100.0;
        final orig = meshInfo.originalDimensions;
        final ratio = orig.height > 0 ? (100.0 / orig.height) : 1.0;
        _targetWidth = orig.width * ratio;
        _targetDepth = orig.depth * ratio;
        _currentStep = 1; // Move to Model Import screen
        _isAnalyzing = false;
      });
    } catch (e) {
      if (mounted) {
        Navigator.of(context, rootNavigator: true).pop();
      }
      setState(() => _isAnalyzing = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to import model: $e')),
        );
      }
    }
  }

  Future<void> _runAnalysis() async {
    if (_loadedFilePath == null) return;
    setState(() => _isAnalyzing = true);
    try {
      final res = await PythonApiService.analyzeModel(
        filePath: _loadedFilePath!,
        targetHeight: _targetHeight,
        maintainProportions: _maintainProportions,
        material: _material,
        machine: _machine,
      );
      setState(() {
        _analysisData = res;
        _currentStep = 3; // Move to Analysis & Slice Plan
        _isAnalyzing = false;
      });
    } catch (e) {
      setState(() => _isAnalyzing = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Analysis failed: $e')),
        );
      }
    }
  }

  Future<void> _startGeneration() async {
    if (_loadedFilePath == null) return;
    setState(() {
      _currentStep = 4; // Generation Screen
      _generationProgress = 5;
      _generationStatus = 'starting';
      _generationMessage = 'Initializing geometry pipeline...';
    });

    try {
      final jobId = await PythonApiService.startGeneration(
        filePath: _loadedFilePath!,
        targetHeight: _targetHeight,
        maintainProportions: _maintainProportions,
        material: _material,
        machine: _machine,
        addLabels: _addLabels,
      );

      // Poll progress loop
      while (true) {
        await Future.delayed(const Duration(milliseconds: 350));
        final statusData = await PythonApiService.pollProgress(jobId);
        final status = statusData['status'] as String;
        final prog = statusData['progress'] as int;
        final msg = statusData['message'] as String? ?? '';

        if (!mounted) break;

        setState(() {
          _generationProgress = prog;
          _generationStatus = status;
          _generationMessage = msg;
        });

        if (status == 'complete') {
          final projId = statusData['project_id'] as String;
          final project = await PythonApiService.getProject(projId);
          setState(() {
            _generatedProject = project;
            _selectedSheetIndex = 1;
            _selectedPiece = project.pieces.isNotEmpty ? project.pieces.first : null;
            _currentStep = 5; // Move to Preview
          });
          break;
        } else if (status == 'failed') {
          final err = statusData['error'] ?? 'Geometry generation failed';
          throw Exception(err);
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: GravoraTheme.laserCutRed,
            content: Text('Generation error: $e'),
          ),
        );
        setState(() => _currentStep = 2);
      }
    }
  }

  Future<void> _saveAllSheets() async {
    if (_generatedProject == null) return;
    final folder = await FilePicker.platform.getDirectoryPath(
      dialogTitle: 'Select Folder to Export All Laser Sheets (SVG)',
    );
    if (folder != null) {
      for (final sheet in _generatedProject!.sheets) {
        final path = '$folder/GRAVORA_Model_Sheet_${sheet.sheetIndex.toString().padLeft(2, '0')}.svg';
        await File(path).writeAsString(sheet.svgContent);
      }
      // Also automatically save the Assembly Guide HTML directly into the same export folder
      try {
        final guideUrl = '${PythonApiService.baseUrl}/export/guide/${_generatedProject!.id}';
        final guideRes = await http.get(Uri.parse(guideUrl));
        if (guideRes.statusCode == 200) {
          await File('$folder/GRAVORA_Assembly_Manual.html').writeAsString(guideRes.body);
        }
      } catch (_) {}

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Exported ${_generatedProject!.sheets.length} sheets + Assembly Manual to $folder')),
        );
      }
    }
  }

  Future<void> _openAssemblyGuideInBrowser() async {
    if (_generatedProject == null) return;
    final url = PythonApiService.getAssemblyGuideUrl(_generatedProject!.id);
    try {
      if (Platform.isWindows) {
        await Process.run('cmd', ['/c', 'start', '', url]);
      }
    } catch (_) {}
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Opening Assembly Manual: $url')),
      );
    }
  }

  void _showAssemblyGuideDialog() {
    if (_generatedProject == null) return;
    final steps = _generatedProject!.assemblySteps;

    showDialog(
      context: context,
      builder: (ctx) {
        return Dialog(
          backgroundColor: GravoraTheme.surfaceWhite,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720, maxHeight: 660),
            child: Padding(
              padding: const EdgeInsets.all(28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.menu_book, color: GravoraTheme.walnutBrown, size: 24),
                      const SizedBox(width: 12),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'GRAVORA ASSEMBLY MANUAL',
                            style: GoogleFonts.cormorantGaramond(
                              fontSize: 22,
                              fontWeight: FontWeight.w700,
                              color: GravoraTheme.walnutBrown,
                              letterSpacing: 1.2,
                            ),
                          ),
                          Text(
                            'Step-by-step physical interlocking sequence for ${_generatedProject!.pieces.length} pieces',
                            style: GoogleFonts.inter(fontSize: 12, color: GravoraTheme.textMuted),
                          ),
                        ],
                      ),
                      const Spacer(),
                      IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () => Navigator.of(ctx).pop(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  const Divider(),
                  const SizedBox(height: 12),
                  Expanded(
                    child: ListView.builder(
                      itemCount: steps.length,
                      itemBuilder: (c, idx) {
                        final step = steps[idx];
                        return Container(
                          margin: const EdgeInsets.only(bottom: 12),
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: GravoraTheme.cardBg,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: GravoraTheme.borderBeige),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    width: 26,
                                    height: 26,
                                    decoration: const BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: GravoraTheme.walnutBrown,
                                    ),
                                    alignment: Alignment.center,
                                    child: Text(
                                      '${step.stepNumber}',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Text(
                                    step.title,
                                    style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w700),
                                  ),
                                  const Spacer(),
                                  Wrap(
                                    spacing: 4,
                                    children: step.piecesInvolved.map((pid) {
                                      return Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: GravoraTheme.walnutBrown.withOpacity(0.12),
                                          borderRadius: BorderRadius.circular(3),
                                        ),
                                        child: Text(
                                          pid,
                                          style: const TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600,
                                            color: GravoraTheme.walnutBrown,
                                          ),
                                        ),
                                      );
                                    }).toList(),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Text(
                                step.description,
                                style: GoogleFonts.inter(fontSize: 13, color: GravoraTheme.charcoal, height: 1.4),
                              ),
                              if (step.notes != null && step.notes!.isNotEmpty) ...[
                                const SizedBox(height: 6),
                                Row(
                                  children: [
                                    const Icon(Icons.info_outline, size: 14, color: GravoraTheme.mutedBrass),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                        step.notes!,
                                        style: GoogleFonts.inter(
                                          fontSize: 11,
                                          fontStyle: FontStyle.italic,
                                          color: GravoraTheme.textMuted,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      OutlinedButton.icon(
                        icon: const Icon(Icons.open_in_browser, size: 16),
                        label: const Text('Open Printable HTML Manual'),
                        onPressed: _openAssemblyGuideInBrowser,
                      ),
                      const SizedBox(width: 12),
                      ElevatedButton(
                        onPressed: () => Navigator.of(ctx).pop(),
                        child: const Text('Done'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _saveAllDxfSheets() async {
    if (_generatedProject == null) return;
    final folder = await FilePicker.platform.getDirectoryPath(
      dialogTitle: 'Select Folder to Export All DXF Sheets',
    );
    if (folder != null) {
      for (final sheet in _generatedProject!.sheets) {
        final path = '$folder/GRAVORA_Sheet_${sheet.sheetIndex.toString().padLeft(2, '0')}.dxf';
        final url = '${PythonApiService.baseUrl}/export/sheet/${_generatedProject!.id}/${sheet.sheetIndex}/dxf';
        try {
          final res = await http.get(Uri.parse(url));
          if (res.statusCode == 200) {
            await File(path).writeAsBytes(res.bodyBytes);
          }
        } catch (_) {}
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Exported ${_generatedProject!.sheets.length} DXF sheets to $folder')),
        );
      }
    }
  }

  Future<void> _saveProjectFile() async {
    if (_generatedProject == null) return;
    final path = await FilePicker.platform.saveFile(
      dialogTitle: 'Save GRAVORA Project File',
      fileName: '${_generatedProject!.name}.gravora',
      type: FileType.custom,
      allowedExtensions: ['gravora'],
    );
    if (path != null) {
      final jsonStr = jsonEncode({
        'id': _generatedProject!.id,
        'name': _generatedProject!.name,
        'created_at': _generatedProject!.createdAt,
        'dimensions': {
          'height': _generatedProject!.scaledDimensions?.height,
          'width': _generatedProject!.scaledDimensions?.width,
          'depth': _generatedProject!.scaledDimensions?.depth,
        },
        'material': _generatedProject!.material.toJson(),
        'machine': _generatedProject!.machine.toJson(),
        'piece_count': _generatedProject!.pieces.length,
        'sheet_count': _generatedProject!.sheets.length,
      });
      await File(path).writeAsString(jsonStr);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Project saved: $path')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        children: [
          // Luxury Top Navigation Header
          GravoraHeader(
            currentStep: _currentStep,
            isBackendOnline: _isBackendOnline,
            onReset: () => setState(() => _currentStep = 0),
            onOpenCalibration: () => showDialog(
              context: context,
              builder: (ctx) => const CalibrationDialog(),
            ),
          ),

          // Main Body
          Expanded(
            child: _buildCurrentStepView(),
          ),
        ],
      ),
    );
  }

  Widget _buildCurrentStepView() {
    switch (_currentStep) {
      case 0:
        return _buildDashboard();
      case 1:
        return _buildImportValidationScreen();
      case 2:
        return _buildModelSizeAndMaterialScreen();
      case 3:
        return _buildAnalysisScreen();
      case 4:
        return _buildGenerationScreen();
      case 5:
        return _buildPreviewScreen();
      case 6:
        return _buildExportScreen();
      default:
        return _buildDashboard();
    }
  }

  // ==========================================
  // STEP 0: HOME / DASHBOARD
  // ==========================================
  Widget _buildDashboard() {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 880),
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 48),
          child: Column(
            children: [
              Text(
                'GRAVORA MODEL GENERATOR',
                style: GoogleFonts.cormorantGaramond(
                  fontSize: 36,
                  fontWeight: FontWeight.w700,
                  color: GravoraTheme.walnutBrown,
                  letterSpacing: 2.0,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                'Turn your 3D Blender designs into precision laser-cut assembly kits.',
                style: GoogleFonts.inter(
                  fontSize: 15,
                  fontWeight: FontWeight.w400,
                  color: GravoraTheme.charcoal,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 40),

              // Primary Action: Dropzone / Import Card
              InkWell(
                onTap: _pickModelFile,
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 32),
                  decoration: BoxDecoration(
                    color: GravoraTheme.surfaceWhite,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: GravoraTheme.mutedBrass.withOpacity(0.4), width: 1.5),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.03),
                        blurRadius: 16,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Column(
                    children: [
                      Container(
                        width: 64,
                        height: 64,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: GravoraTheme.cardBg,
                          border: Border.all(color: GravoraTheme.borderBeige),
                        ),
                        child: const Icon(Icons.file_upload_outlined, size: 30, color: GravoraTheme.walnutBrown),
                      ),
                      const SizedBox(height: 20),
                      Text(
                        'Import 3D Model',
                        style: GoogleFonts.cormorantGaramond(
                          fontSize: 24,
                          fontWeight: FontWeight.w700,
                          color: GravoraTheme.walnutBrown,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Supports .STL and .OBJ geometry from Blender',
                        style: GoogleFonts.inter(fontSize: 13, color: GravoraTheme.textMuted),
                      ),
                      const SizedBox(height: 20),
                      ElevatedButton(
                        onPressed: _pickModelFile,
                        child: const Text('Browse Computer'),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 32),

              // Secondary Quick-Test Card
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: GravoraTheme.cardBg,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: GravoraTheme.borderBeige),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.auto_awesome, color: GravoraTheme.mutedBrass, size: 24),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Quick Verification Test',
                            style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w600),
                          ),
                          Text(
                            'Load the standardized low-poly lion test model (100 mm height, 3.15 mm plywood).',
                            style: GoogleFonts.inter(fontSize: 12, color: GravoraTheme.textMuted),
                          ),
                        ],
                      ),
                    ),
                    OutlinedButton(
                      onPressed: _loadSampleLion,
                      child: const Text('Load Lion Sample'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ==========================================
  // STEP 1: MODEL IMPORTED & VALIDATION
  // ==========================================
  Widget _buildImportValidationScreen() {
    if (_meshInfo == null) return _buildDashboard();

    return Padding(
      padding: const EdgeInsets.all(32),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Left: 3D Model Viewer
          Expanded(
            flex: 5,
            child: Model3DViewer(
              meshInfo: _meshInfo,
              targetHeight: _targetHeight,
              sliceCount: _meshInfo!.estimatedSliceCount,
              showSlices: false,
            ),
          ),

          const SizedBox(width: 32),

          // Right: Model Statistics & Watertight Status
          Expanded(
            flex: 4,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'MODEL IMPORTED',
                    style: GoogleFonts.cormorantGaramond(
                      fontSize: 24,
                      fontWeight: FontWeight.w700,
                      color: GravoraTheme.walnutBrown,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _meshInfo!.fileName,
                    style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w600, color: GravoraTheme.charcoal),
                  ),

                  const SizedBox(height: 20),

                  // Watertight Status Card
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: _meshInfo!.isWatertight
                          ? GravoraTheme.validGreen.withOpacity(0.08)
                          : GravoraTheme.warningAmber.withOpacity(0.08),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                        color: _meshInfo!.isWatertight
                            ? GravoraTheme.validGreen.withOpacity(0.3)
                            : GravoraTheme.warningAmber.withOpacity(0.4),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          _meshInfo!.isWatertight ? Icons.check_circle : Icons.warning_amber_rounded,
                          color: _meshInfo!.isWatertight ? GravoraTheme.validGreen : GravoraTheme.warningAmber,
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _meshInfo!.isWatertight ? 'Watertight Mesh: YES' : 'Non-Manifold Warning',
                                style: GoogleFonts.inter(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: _meshInfo!.isWatertight ? GravoraTheme.validGreen : GravoraTheme.warningAmber,
                                ),
                              ),
                              Text(
                                _meshInfo!.isWatertight
                                    ? 'Topology is sealed and solid. Suitable for automated interlocking slices.'
                                    : 'Model has open edges. Slicing algorithm will apply auto-polygon buffering.',
                                style: GoogleFonts.inter(fontSize: 11, color: GravoraTheme.charcoal),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 24),

                  // Geometry Metrics Grid
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: GravoraTheme.surfaceWhite,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: GravoraTheme.borderBeige),
                    ),
                    child: Column(
                      children: [
                        _metricRow('Original Width (X)', '${_meshInfo!.originalDimensions.width} mm'),
                        const Divider(),
                        _metricRow('Original Depth (Y)', '${_meshInfo!.originalDimensions.depth} mm'),
                        const Divider(),
                        _metricRow('Original Height (Z)', '${_meshInfo!.originalDimensions.height} mm'),
                        const Divider(),
                        _metricRow('Triangles', '${_meshInfo!.trianglesCount}'),
                        const Divider(),
                        _metricRow('Vertices', '${_meshInfo!.verticesCount}'),
                        const Divider(),
                        _metricRow('Orientation', _meshInfo!.orientation),
                      ],
                    ),
                  ),

                  const SizedBox(height: 32),

                  Row(
                    children: [
                      OutlinedButton(
                        onPressed: () => setState(() => _currentStep = 0),
                        child: const Text('Back'),
                      ),
                      const Spacer(),
                      ElevatedButton.icon(
                        onPressed: () => setState(() => _currentStep = 2),
                        icon: const Icon(Icons.arrow_forward, size: 16),
                        label: const Text('Configure Model Size'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _metricRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: GoogleFonts.inter(fontSize: 12, color: GravoraTheme.textMuted)),
          Text(value, style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600, color: GravoraTheme.charcoal)),
        ],
      ),
    );
  }

  // ==========================================
  // STEP 2: MODEL SIZE & MATERIAL
  // ==========================================
  Widget _buildModelSizeAndMaterialScreen() {
    return Padding(
      padding: const EdgeInsets.all(32),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Left: 3D Preview with Live Height
          Expanded(
            flex: 5,
            child: Model3DViewer(
              meshInfo: _meshInfo,
              targetHeight: _targetHeight,
              sliceCount: _meshInfo?.estimatedSliceCount ?? 16,
              showSlices: true,
            ),
          ),

          const SizedBox(width: 32),

          // Right: Scaling & Material Controls
          Expanded(
            flex: 4,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Dimension Input
                  DimensionInputWidget(
                    meshInfo: _meshInfo,
                    currentHeight: _targetHeight,
                    currentWidth: _targetWidth,
                    currentDepth: _targetDepth,
                    maintainProportions: _maintainProportions,
                    onChanged: (h, w, d, prop) {
                      setState(() {
                        _targetHeight = h;
                        _targetWidth = w;
                        _targetDepth = d;
                        _maintainProportions = prop;
                      });
                    },
                  ),

                  const SizedBox(height: 24),

                  // Material Profile Card
                  Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: GravoraTheme.surfaceWhite,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: GravoraTheme.borderBeige),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'MATERIAL PROFILE',
                              style: GoogleFonts.cormorantGaramond(
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                                color: GravoraTheme.walnutBrown,
                              ),
                            ),
                            DropdownButton<String>(
                              value: _material.name,
                              items: MaterialProfile.presets.map((p) {
                                return DropdownMenuItem(value: p.name, child: Text(p.name));
                              }).toList(),
                              onChanged: (name) {
                                if (name != null) {
                                  setState(() {
                                    _material = MaterialProfile.presets.firstWhere((p) => p.name == name);
                                  });
                                }
                              },
                            ),
                          ],
                        ),

                        const SizedBox(height: 16),

                        // Thickness & Kerf values
                        Row(
                          children: [
                            Expanded(
                              child: _buildParamBox(
                                'Actual Thickness',
                                '${_material.actualThickness} mm',
                                'Measured with caliper',
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: _buildParamBox(
                                'Laser Kerf',
                                '${_material.laserKerf} mm',
                                'Beam width',
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: 12),

                        Row(
                          children: [
                            Expanded(
                              child: _buildParamBox(
                                'Joint Clearance',
                                '${_material.jointClearance} mm',
                                'Fit tolerance',
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: _buildParamBox(
                                'Effective Slot Width',
                                '${_material.slotWidth} mm',
                                'thickness + kerf + fit',
                                highlight: true,
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: 16),

                        // Expandable Advanced Settings
                        InkWell(
                          onTap: () => setState(() => _showAdvancedMaterial = !_showAdvancedMaterial),
                          child: Row(
                            children: [
                              Icon(
                                _showAdvancedMaterial ? Icons.expand_less : Icons.expand_more,
                                size: 18,
                                color: GravoraTheme.walnutBrown,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                _showAdvancedMaterial ? 'Hide Advanced Settings' : 'Advanced Material Settings',
                                style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w600, color: GravoraTheme.walnutBrown),
                              ),
                            ],
                          ),
                        ),

                        if (_showAdvancedMaterial) ...[
                          const SizedBox(height: 14),
                          _metricRow('Minimum Piece Width', '${_material.minPieceWidth} mm'),
                          _metricRow('Min Structural Thickness', '${_material.minStructuralThickness} mm'),
                          _metricRow('Lead-in Chamfer', '${_material.leadInChamfer} mm'),
                        ],
                      ],
                    ),
                  ),

                  const SizedBox(height: 32),

                  Row(
                    children: [
                      OutlinedButton(
                        onPressed: () => setState(() => _currentStep = 1),
                        child: const Text('Back'),
                      ),
                      const Spacer(),
                      ElevatedButton.icon(
                        onPressed: _isAnalyzing ? null : _runAnalysis,
                        icon: _isAnalyzing
                            ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                            : const Icon(Icons.analytics_outlined, size: 16),
                        label: Text(_isAnalyzing ? 'Analyzing...' : 'Analyze Model Geometry'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildParamBox(String label, String value, String sub, {bool highlight = false}) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: highlight ? GravoraTheme.walnutBrown.withOpacity(0.06) : GravoraTheme.cardBg,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: highlight ? GravoraTheme.walnutBrown : GravoraTheme.borderBeige,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: GoogleFonts.inter(fontSize: 11, color: GravoraTheme.textMuted)),
          const SizedBox(height: 2),
          Text(
            value,
            style: GoogleFonts.inter(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: highlight ? GravoraTheme.walnutBrown : GravoraTheme.charcoal,
            ),
          ),
          Text(sub, style: GoogleFonts.inter(fontSize: 10, color: GravoraTheme.textMuted.withOpacity(0.8))),
        ],
      ),
    );
  }

  // ==========================================
  // STEP 3: ANALYSIS & SLICE PLAN
  // ==========================================
  Widget _buildAnalysisScreen() {
    if (_analysisData == null) return _buildModelSizeAndMaterialScreen();

    final analysis = _analysisData!['analysis'] as Map<String, dynamic>;
    final orientation = _analysisData!['orientation'] as Map<String, dynamic>;
    final slicePlan = _analysisData!['slice_plan'] as Map<String, dynamic>;

    final totalSlices = (analysis['estimated_slice_count'] as int? ?? 24);
    final primarySlices = (analysis['primary_slice_count'] as int? ?? 12);
    final crossSlices = (analysis['cross_slice_count'] as int? ?? 12);

    return Padding(
      padding: const EdgeInsets.all(32),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Left: 3D Visualization of Slicing Planes
          Expanded(
            flex: 5,
            child: Model3DViewer(
              meshInfo: _meshInfo,
              targetHeight: _targetHeight,
              sliceCount: totalSlices,
              showSlices: true,
            ),
          ),

          const SizedBox(width: 32),

          // Right: Slicing Plan Details
          Expanded(
            flex: 4,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'AUTOMATIC SLICE PLANNING',
                    style: GoogleFonts.cormorantGaramond(
                      fontSize: 24,
                      fontWeight: FontWeight.w700,
                      color: GravoraTheme.walnutBrown,
                    ),
                  ),
                  Text(
                    'Engine determined optimal construction for 150 × 150 mm bed.',
                    style: GoogleFonts.inter(fontSize: 12, color: GravoraTheme.textMuted),
                  ),

                  const SizedBox(height: 20),

                  // Strategy Card
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: GravoraTheme.surfaceWhite,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: GravoraTheme.borderBeige),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.grid_4x4, color: GravoraTheme.mutedBrass),
                            const SizedBox(width: 12),
                            Text(
                              orientation['recommended_label'] ?? 'Vertical Interlocking Grid',
                              style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w700),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          orientation['reasoning'] ?? '',
                          style: GoogleFonts.inter(fontSize: 12, color: GravoraTheme.charcoal),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 20),

                  // Metrics Summary
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: GravoraTheme.surfaceWhite,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: GravoraTheme.borderBeige),
                    ),
                    child: Column(
                      children: [
                        _metricRow('Total Calculated Slices', '$totalSlices pieces'),
                        const Divider(),
                        _metricRow('Primary Axis Slices (X)', '$primarySlices planes (spacing ~${slicePlan['primary_spacing']} mm)'),
                        const Divider(),
                        _metricRow('Cross Axis Slices (Y)', '$crossSlices planes (spacing ~${slicePlan['cross_spacing']} mm)'),
                        const Divider(),
                        _metricRow('Curvature Complexity', '${((analysis['complexity'] as num? ?? 0.5) * 100).toInt()}%'),
                        const Divider(),
                        _metricRow('Thin Region Alerts', '${analysis['thin_regions']} regions'),
                      ],
                    ),
                  ),

                  const SizedBox(height: 20),

                  // Add Piece Labels Checkbox
                  CheckboxListTile(
                    title: Text(
                      'Add Piece Labels (A01, B02...)',
                      style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      'Engraves unique IDs on each piece for easy physical assembly.',
                      style: GoogleFonts.inter(fontSize: 11, color: GravoraTheme.textMuted),
                    ),
                    value: _addLabels,
                    activeColor: GravoraTheme.walnutBrown,
                    onChanged: (val) => setState(() => _addLabels = val ?? true),
                  ),

                  const SizedBox(height: 32),

                  Row(
                    children: [
                      OutlinedButton(
                        onPressed: () => setState(() => _currentStep = 2),
                        child: const Text('Back'),
                      ),
                      const Spacer(),
                      ElevatedButton.icon(
                        onPressed: _startGeneration,
                        icon: const Icon(Icons.flash_on, size: 16),
                        label: const Text('Generate Interlocking Kit'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // STEP 4: GENERATION PROGRESS
  // ==========================================
  Widget _buildGenerationScreen() {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 700),
          child: ProgressPanelWidget(
            progress: _generationProgress,
            status: _generationStatus,
            message: _generationMessage,
          ),
        ),
      ),
    );
  }

  // ==========================================
  // STEP 5: PREVIEW (3D / 2D PIECES / SHEETS)
  // ==========================================
  Widget _buildPreviewScreen() {
    if (_generatedProject == null) return _buildDashboard();

    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Top Bar with Tabs and Next action
          Row(
            children: [
              SizedBox(
                width: 380,
                child: TabBar(
                  controller: _previewTabController,
                  labelColor: GravoraTheme.walnutBrown,
                  unselectedLabelColor: GravoraTheme.textMuted,
                  indicatorColor: GravoraTheme.walnutBrown,
                  indicatorWeight: 3,
                  labelStyle: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w700),
                  tabs: const [
                    Tab(text: '3D MODEL'),
                    Tab(text: '2D PIECES'),
                    Tab(text: 'LASER SHEETS'),
                  ],
                ),
              ),

              const Spacer(),

              // Manufacturing Status Indicator
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: GravoraTheme.validGreen.withOpacity(0.08),
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: GravoraTheme.validGreen.withOpacity(0.3)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.verified_outlined, size: 16, color: GravoraTheme.validGreen),
                    const SizedBox(width: 8),
                    Text(
                      '${_generatedProject!.pieces.length} Pieces  •  ${_generatedProject!.sheets.length} Sheets (150×150)',
                      style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w600, color: GravoraTheme.validGreen),
                    ),
                  ],
                ),
              ),

              const SizedBox(width: 16),

              OutlinedButton.icon(
                onPressed: _showAssemblyGuideDialog,
                icon: const Icon(Icons.menu_book_outlined, size: 16),
                label: const Text('Assembly Guide'),
              ),

              const SizedBox(width: 12),

              ElevatedButton.icon(
                onPressed: () => setState(() => _currentStep = 6),
                icon: const Icon(Icons.download, size: 16),
                label: const Text('Export Files'),
              ),
            ],
          ),

          const SizedBox(height: 20),

          // Tab Content
          Expanded(
            child: TabBarView(
              controller: _previewTabController,
              children: [
                // Tab 1: 3D Model
                Model3DViewer(
                  meshInfo: _meshInfo,
                  pieces: _generatedProject?.pieces,
                  targetHeight: _targetHeight,
                  sliceCount: _generatedProject!.pieces.length,
                  showSlices: true,
                ),

                // Tab 2: 2D Pieces
                _build2DPiecesView(),

                // Tab 3: Laser Sheets
                _buildLaserSheetsView(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _build2DPiecesView() {
    final pieces = _generatedProject!.pieces;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Left: Grid of Pieces
        Expanded(
          flex: 6,
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: GravoraTheme.surfaceWhite,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: GravoraTheme.borderBeige),
            ),
            child: GridView.builder(
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 4,
                childAspectRatio: 0.95,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
              ),
              itemCount: pieces.length,
              itemBuilder: (ctx, idx) {
                final p = pieces[idx];
                final isSelected = _selectedPiece?.pieceId == p.pieceId;
                return PieceCardWidget(
                  piece: p,
                  isSelected: isSelected,
                  onTap: () => setState(() => _selectedPiece = p),
                );
              },
            ),
          ),
        ),

        const SizedBox(width: 24),

        // Right: Inspector Panel for Selected Piece
        Expanded(
          flex: 4,
          child: Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: GravoraTheme.surfaceWhite,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: GravoraTheme.borderBeige),
            ),
            child: _selectedPiece != null
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Piece ${_selectedPiece!.pieceId}',
                            style: GoogleFonts.cormorantGaramond(
                              fontSize: 24,
                              fontWeight: FontWeight.w700,
                              color: GravoraTheme.walnutBrown,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: GravoraTheme.cardBg,
                              borderRadius: BorderRadius.circular(4),
                              border: Border.all(color: GravoraTheme.borderBeige),
                            ),
                            child: Text(
                              'Sheet ${_selectedPiece!.sheetIndex?.toString().padLeft(2, '0') ?? '--'}',
                              style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w600),
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 16),

                      // Piece Vector Silhouette Preview
                      PieceSilhouetteWidget(
                        piece: _selectedPiece!,
                        height: 160,
                      ),

                      const SizedBox(height: 16),

                      _metricRow('Bounding Width', '${_selectedPiece!.width.toStringAsFixed(1)} mm'),
                      const Divider(),
                      _metricRow('Bounding Height', '${_selectedPiece!.height.toStringAsFixed(1)} mm'),
                      const Divider(),
                      _metricRow('Surface Area', '${_selectedPiece!.areaMm2.toStringAsFixed(1)} mm²'),
                      const Divider(),
                      _metricRow('Interlocking Slots', '${_selectedPiece!.slots.length}'),

                      const SizedBox(height: 24),

                      Text(
                        'Interlocking Mating Slots',
                        style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 8),

                      Expanded(
                        child: ListView.builder(
                          itemCount: _selectedPiece!.slots.length,
                          itemBuilder: (ctx, sIdx) {
                            final slot = _selectedPiece!.slots[sIdx];
                            return Container(
                              margin: const EdgeInsets.only(bottom: 8),
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: GravoraTheme.cardBg,
                                borderRadius: BorderRadius.circular(4),
                                border: Border.all(color: GravoraTheme.borderBeige),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    slot.isTopSlot ? Icons.arrow_downward : Icons.arrow_upward,
                                    size: 16,
                                    color: GravoraTheme.walnutBrown,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    '${slot.jointId} ↔ ${slot.matingPieceId}',
                                    style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w600),
                                  ),
                                  const Spacer(),
                                  Text(
                                    'Depth: ${slot.depth}mm • W: ${slot.width}mm',
                                    style: GoogleFonts.inter(fontSize: 11, color: GravoraTheme.textMuted),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  )
                : const Center(child: Text('Select a piece to inspect')),
          ),
        ),
      ],
    );
  }

  Widget _buildLaserSheetsView() {
    final sheets = _generatedProject!.sheets;
    if (sheets.isEmpty) return const Center(child: Text('No sheets generated'));

    final currentSheet = sheets[_selectedSheetIndex - 1];

    return SheetPreviewWidget(
      sheet: currentSheet,
      totalSheets: sheets.length,
      selectedPieceId: _selectedPiece?.pieceId,
      onPrevious: _selectedSheetIndex > 1
          ? () => setState(() => _selectedSheetIndex--)
          : null,
      onNext: _selectedSheetIndex < sheets.length
          ? () => setState(() => _selectedSheetIndex++)
          : null,
    );
  }

  // ==========================================
  // STEP 6: EXPORT SCREEN
  // ==========================================
  Widget _buildExportScreen() {
    if (_generatedProject == null) return _buildDashboard();

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 780),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(32),
          child: Column(
            children: [
              Text(
                'PRODUCTION EXPORT',
                style: GoogleFonts.cormorantGaramond(
                  fontSize: 28,
                  fontWeight: FontWeight.w700,
                  color: GravoraTheme.walnutBrown,
                  letterSpacing: 1.5,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Precision 150 × 150 mm laser-ready files and assembly instructions.',
                style: GoogleFonts.inter(fontSize: 13, color: GravoraTheme.textMuted),
              ),

              const SizedBox(height: 36),

              // Export Options Grid
              _buildExportOptionCard(
                icon: Icons.layers_outlined,
                title: 'Export Laser Sheets (SVG)',
                description: 'Real-world millimetre SVGs with red hairline cut paths (#FF0000) for LightBurn & LaserGRBL.',
                buttonText: 'Export ${_generatedProject!.sheets.length} SVG Sheets',
                onPressed: _saveAllSheets,
              ),

              const SizedBox(height: 16),

              _buildExportOptionCard(
                icon: Icons.architecture,
                title: 'Export AutoCAD DXF (.dxf)',
                description: 'Real-world millimetre DXF vector files with separate CUT and LABELS layers.',
                buttonText: 'Export ${_generatedProject!.sheets.length} DXF Sheets',
                onPressed: _saveAllDxfSheets,
              ),

              const SizedBox(height: 16),

              _buildExportOptionCard(
                icon: Icons.menu_book_outlined,
                title: 'Printable Assembly Guide (HTML)',
                description: 'Sequenced step-by-step wooden assembly guide with piece index and mating matrix.',
                buttonText: 'Open Assembly Guide in Browser',
                onPressed: _openAssemblyGuideInBrowser,
              ),

              const SizedBox(height: 16),

              _buildExportOptionCard(
                icon: Icons.save_alt,
                title: 'Save GRAVORA Project (.gravora)',
                description: 'Complete project file saving dimensions, material, machine profiles, and nesting layouts.',
                buttonText: 'Save .gravora File',
                onPressed: _saveProjectFile,
              ),

              const SizedBox(height: 36),

              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  OutlinedButton(
                    onPressed: () => setState(() => _currentStep = 5),
                    child: const Text('Back to Preview'),
                  ),
                  const SizedBox(width: 16),
                  ElevatedButton(
                    onPressed: () => setState(() => _currentStep = 0),
                    child: const Text('Start New Project'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildExportOptionCard({
    required IconData icon,
    required String title,
    required String description,
    required String buttonText,
    required VoidCallback onPressed,
  }) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: GravoraTheme.surfaceWhite,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: GravoraTheme.borderBeige),
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: GravoraTheme.cardBg,
              border: Border.all(color: GravoraTheme.borderBeige),
            ),
            child: Icon(icon, color: GravoraTheme.walnutBrown, size: 22),
          ),
          const SizedBox(width: 20),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                Text(
                  description,
                  style: GoogleFonts.inter(fontSize: 12, color: GravoraTheme.textMuted),
                ),
              ],
            ),
          ),
          const SizedBox(width: 16),
          ElevatedButton(
            onPressed: onPressed,
            child: Text(buttonText),
          ),
        ],
      ),
    );
  }
}

