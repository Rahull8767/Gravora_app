import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../core/theme/gravora_theme.dart';
import '../models/model_info.dart';

class DimensionInputWidget extends StatefulWidget {
  final MeshInfo? meshInfo;
  final double currentHeight;
  final double currentWidth;
  final double currentDepth;
  final bool maintainProportions;
  final Function(double height, double width, double depth, bool proportions) onChanged;

  const DimensionInputWidget({
    super.key,
    this.meshInfo,
    required this.currentHeight,
    required this.currentWidth,
    required this.currentDepth,
    required this.maintainProportions,
    required this.onChanged,
  });

  @override
  State<DimensionInputWidget> createState() => _DimensionInputWidgetState();
}

class _DimensionInputWidgetState extends State<DimensionInputWidget> {
  late TextEditingController _heightController;
  late TextEditingController _widthController;
  late TextEditingController _depthController;
  late bool _maintainProportions;

  @override
  void initState() {
    super.initState();
    _maintainProportions = widget.maintainProportions;
    _heightController = TextEditingController(text: widget.currentHeight.toStringAsFixed(1));
    _widthController = TextEditingController(text: widget.currentWidth.toStringAsFixed(1));
    _depthController = TextEditingController(text: widget.currentDepth.toStringAsFixed(1));
  }

  @override
  void didUpdateWidget(covariant DimensionInputWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.currentHeight != widget.currentHeight && !_heightController.selection.isValid) {
      _heightController.text = widget.currentHeight.toStringAsFixed(1);
    }
    if (oldWidget.currentWidth != widget.currentWidth && !_widthController.selection.isValid) {
      _widthController.text = widget.currentWidth.toStringAsFixed(1);
    }
    if (oldWidget.currentDepth != widget.currentDepth && !_depthController.selection.isValid) {
      _depthController.text = widget.currentDepth.toStringAsFixed(1);
    }
  }

  void _onHeightChanged(String val) {
    final h = double.tryParse(val);
    if (h == null || h <= 0) return;

    if (_maintainProportions && widget.meshInfo != null) {
      final orig = widget.meshInfo!.originalDimensions;
      final ratio = h / (orig.height > 0 ? orig.height : 1.0);
      final w = orig.width * ratio;
      final d = orig.depth * ratio;
      _widthController.text = w.toStringAsFixed(1);
      _depthController.text = d.toStringAsFixed(1);
      widget.onChanged(h, w, d, true);
    } else {
      widget.onChanged(
        h,
        double.tryParse(_widthController.text) ?? widget.currentWidth,
        double.tryParse(_depthController.text) ?? widget.currentDepth,
        false,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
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
            children: [
              Text(
                'FINAL PHYSICAL MODEL SIZE',
                style: GoogleFonts.cormorantGaramond(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: GravoraTheme.walnutBrown,
                  letterSpacing: 1.0,
                ),
              ),
              const Spacer(),
              // Maintain Proportions Switch
              InkWell(
                onTap: () {
                  setState(() {
                    _maintainProportions = !_maintainProportions;
                    if (_maintainProportions) {
                      _onHeightChanged(_heightController.text);
                    }
                  });
                },
                child: Row(
                  children: [
                    Checkbox(
                      value: _maintainProportions,
                      activeColor: GravoraTheme.walnutBrown,
                      onChanged: (val) {
                        setState(() {
                          _maintainProportions = val ?? true;
                          if (_maintainProportions) {
                            _onHeightChanged(_heightController.text);
                          }
                        });
                      },
                    ),
                    Text(
                      'Maintain proportions',
                      style: GoogleFonts.inter(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: GravoraTheme.charcoal,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 20),

          // Dimensions Input Row
          Row(
            children: [
              // Height
              Expanded(
                child: _buildDimensionBox(
                  label: 'Height (Z)',
                  controller: _heightController,
                  isPrimary: true,
                  onChanged: _onHeightChanged,
                ),
              ),
              const SizedBox(width: 16),
              // Width
              Expanded(
                child: _buildDimensionBox(
                  label: 'Width (X)',
                  controller: _widthController,
                  isReadOnly: _maintainProportions,
                  onChanged: (val) {
                    if (!_maintainProportions) {
                      widget.onChanged(
                        double.tryParse(_heightController.text) ?? widget.currentHeight,
                        double.tryParse(val) ?? widget.currentWidth,
                        double.tryParse(_depthController.text) ?? widget.currentDepth,
                        false,
                      );
                    }
                  },
                ),
              ),
              const SizedBox(width: 16),
              // Depth
              Expanded(
                child: _buildDimensionBox(
                  label: 'Depth (Y)',
                  controller: _depthController,
                  isReadOnly: _maintainProportions,
                  onChanged: (val) {
                    if (!_maintainProportions) {
                      widget.onChanged(
                        double.tryParse(_heightController.text) ?? widget.currentHeight,
                        double.tryParse(_widthController.text) ?? widget.currentWidth,
                        double.tryParse(val) ?? widget.currentDepth,
                        false,
                      );
                    }
                  },
                ),
              ),
            ],
          ),

          const SizedBox(height: 20),

          // Feedback Box
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: GravoraTheme.cardBg,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(
                color: _maintainProportions
                    ? GravoraTheme.borderBeige
                    : GravoraTheme.warningAmber.withOpacity(0.4),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  _maintainProportions ? Icons.check_circle_outline : Icons.warning_amber_rounded,
                  size: 18,
                  color: _maintainProportions ? GravoraTheme.walnutBrown : GravoraTheme.warningAmber,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    _maintainProportions
                        ? 'FINAL SIZE: ${_heightController.text} × ${_widthController.text} × ${_depthController.text} mm  •  ✓ Proportions maintained'
                        : 'Changing multiple dimensions independently may distort the original 3D geometry.',
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: _maintainProportions ? GravoraTheme.charcoal : GravoraTheme.warningAmber,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDimensionBox({
    required String label,
    required TextEditingController controller,
    bool isPrimary = false,
    bool isReadOnly = false,
    required Function(String) onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              label,
              style: GoogleFonts.inter(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: isPrimary ? GravoraTheme.walnutBrown : GravoraTheme.textMuted,
              ),
            ),
            if (isReadOnly)
              Text(
                ' (Auto)',
                style: GoogleFonts.inter(fontSize: 11, color: GravoraTheme.textMuted.withOpacity(0.7)),
              ),
          ],
        ),
        const SizedBox(height: 6),
        TextField(
          controller: controller,
          readOnly: isReadOnly,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          onChanged: onChanged,
          style: GoogleFonts.inter(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: isReadOnly ? GravoraTheme.textMuted : GravoraTheme.charcoal,
          ),
          decoration: InputDecoration(
            suffixText: 'mm',
            suffixStyle: GoogleFonts.inter(fontSize: 12, color: GravoraTheme.textMuted),
            fillColor: isReadOnly ? const Color(0xFFF2ECE1) : GravoraTheme.surfaceWhite,
          ),
        ),
      ],
    );
  }
}

