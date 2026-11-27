import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:file_picker/file_picker.dart';
import '../core/theme/gravora_theme.dart';
import '../services/python_api.dart';

class CalibrationDialog extends StatefulWidget {
  const CalibrationDialog({super.key});

  @override
  State<CalibrationDialog> createState() => _CalibrationDialogState();
}

class _CalibrationDialogState extends State<CalibrationDialog> {
  double _baseThickness = 3.0;
  String? _svgContent;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _generateComb();
  }

  Future<void> _generateComb() async {
    setState(() => _isLoading = true);
    try {
      final svg = await PythonApiService.generateCalibrationComb(_baseThickness);
      setState(() {
        _svgContent = svg;
        _isLoading = false;
      });
    } catch (e) {
      setState(() => _isLoading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error generating comb: $e')),
        );
      }
    }
  }

  Future<void> _saveSvg() async {
    if (_svgContent == null) return;
    final path = await FilePicker.platform.saveFile(
      dialogTitle: 'Save Slot Calibration Comb SVG',
      fileName: 'GRAVORA_Slot_Calibration_${_baseThickness.toStringAsFixed(1)}mm.svg',
      type: FileType.custom,
      allowedExtensions: ['svg'],
    );
    if (path != null) {
      final file = File(path);
      await file.writeAsString(_svgContent!);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Saved calibration comb to: $path')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: GravoraTheme.surfaceWhite,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      child: Container(
        width: 750,
        height: 600,
        padding: const EdgeInsets.all(28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'JOINT SLOT CALIBRATION WIZARD',
                      style: GoogleFonts.cormorantGaramond(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        color: GravoraTheme.walnutBrown,
                        letterSpacing: 1.0,
                      ),
                    ),
                    Text(
                      'Physically test laser kerf and friction fit on your 150 × 150 mm laser bed.',
                      style: GoogleFonts.inter(fontSize: 12, color: GravoraTheme.textMuted),
                    ),
                  ],
                ),
                const Spacer(),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),

            const SizedBox(height: 20),

            // Material Thickness Selector
            Row(
              children: [
                Text(
                  'Nominal Thickness: ',
                  style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600),
                ),
                const SizedBox(width: 12),
                DropdownButton<double>(
                  value: _baseThickness,
                  items: const [
                    DropdownMenuItem(value: 3.0, child: Text('3.0 mm Plywood / MDF')),
                    DropdownMenuItem(value: 4.0, child: Text('4.0 mm Plywood')),
                    DropdownMenuItem(value: 5.0, child: Text('5.0 mm Plywood')),
                  ],
                  onChanged: (val) {
                    if (val != null) {
                      setState(() => _baseThickness = val);
                      _generateComb();
                    }
                  },
                ),
                const Spacer(),
                ElevatedButton.icon(
                  onPressed: _saveSvg,
                  icon: const Icon(Icons.download, size: 16),
                  label: const Text('Export Calibration SVG'),
                ),
              ],
            ),

            const SizedBox(height: 20),

            // Interactive Preview
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  color: const Color(0xFFFAFAF8),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: GravoraTheme.borderBeige),
                ),
                child: _isLoading
                    ? const Center(child: CircularProgressIndicator(color: GravoraTheme.walnutBrown))
                    : _svgContent != null
                        ? SvgPicture.string(_svgContent!, fit: BoxFit.contain)
                        : const Center(child: Text('No preview')),
              ),
            ),

            const SizedBox(height: 16),

            // Instructions text
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: GravoraTheme.cardBg,
                borderRadius: BorderRadius.circular(4),
                border: Border.all(color: GravoraTheme.borderBeige),
              ),
              child: Text(
                'Cut this sheet with your target laser speed and power settings. '
                'Slide the TEST TAB into the graduated slots to find the snug friction fit. '
                'Enter that slot width into your Material Profile.',
                style: GoogleFonts.inter(fontSize: 11, color: GravoraTheme.charcoal),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

