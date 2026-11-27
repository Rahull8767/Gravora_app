import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:google_fonts/google_fonts.dart';
import '../core/theme/gravora_theme.dart';
import '../models/project.dart';

class SheetPreviewWidget extends StatefulWidget {
  final SheetInfo sheet;
  final int totalSheets;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;
  final String? selectedPieceId;

  const SheetPreviewWidget({
    super.key,
    required this.sheet,
    required this.totalSheets,
    this.onPrevious,
    this.onNext,
    this.selectedPieceId,
  });

  @override
  State<SheetPreviewWidget> createState() => _SheetPreviewWidgetState();
}

class _SheetPreviewWidgetState extends State<SheetPreviewWidget> {
  final TransformationController _transController = TransformationController();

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
          // Header & Navigation
          Row(
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'SHEET ${widget.sheet.sheetIndex.toString().padLeft(2, '0')} / ${widget.totalSheets.toString().padLeft(2, '0')}',
                    style: GoogleFonts.cormorantGaramond(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: GravoraTheme.walnutBrown,
                      letterSpacing: 1.0,
                    ),
                  ),
                  Text(
                    '150 × 150 mm Bed  •  ${widget.sheet.pieceIds.length} pieces  •  ${widget.sheet.wastePercentage}% waste',
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      color: GravoraTheme.textMuted,
                    ),
                  ),
                ],
              ),
              const Spacer(),
              // Sheet Switcher buttons
              IconButton(
                onPressed: widget.onPrevious,
                icon: const Icon(Icons.arrow_back_ios_new, size: 16),
                color: widget.onPrevious != null ? GravoraTheme.walnutBrown : GravoraTheme.borderBeige,
                tooltip: 'Previous Sheet',
              ),
              Text(
                '${widget.sheet.sheetIndex} of ${widget.totalSheets}',
                style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600),
              ),
              IconButton(
                onPressed: widget.onNext,
                icon: const Icon(Icons.arrow_forward_ios, size: 16),
                color: widget.onNext != null ? GravoraTheme.walnutBrown : GravoraTheme.borderBeige,
                tooltip: 'Next Sheet',
              ),
              const SizedBox(width: 8),
              IconButton(
                onPressed: () => _transController.value = Matrix4.identity(),
                icon: const Icon(Icons.center_focus_strong, size: 18),
                color: GravoraTheme.textMuted,
                tooltip: 'Reset Zoom',
              ),
            ],
          ),

          const SizedBox(height: 16),

          // Laser Bed Canvas with InteractiveViewer
          Expanded(
            child: Center(
              child: Container(
                decoration: BoxDecoration(
                  color: const Color(0xFFFAFAF8),
                  borderRadius: BorderRadius.circular(4),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.04),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: InteractiveViewer(
                  transformationController: _transController,
                  minScale: 0.8,
                  maxScale: 4.0,
                  child: AspectRatio(
                    aspectRatio: 1.0, // 150 x 150 mm square
                    child: Container(
                      margin: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        border: Border.all(color: const Color(0xFF888888), width: 0.8),
                      ),
                      child: widget.sheet.svgContent.isNotEmpty
                          ? SvgPicture.string(
                              widget.sheet.svgContent,
                              fit: BoxFit.contain,
                            )
                          : Center(
                              child: Text(
                                'No SVG content available',
                                style: GoogleFonts.inter(fontSize: 12, color: GravoraTheme.textMuted),
                              ),
                            ),
                    ),
                  ),
                ),
              ),
            ),
          ),

          const SizedBox(height: 14),

          // Pieces on this sheet pills
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: widget.sheet.pieceIds.map((pid) {
              final isMatch = widget.selectedPieceId == pid;
              return Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: isMatch ? GravoraTheme.walnutBrown : GravoraTheme.cardBg,
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(
                    color: isMatch ? GravoraTheme.walnutBrown : GravoraTheme.borderBeige,
                  ),
                ),
                child: Text(
                  pid,
                  style: GoogleFonts.inter(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: isMatch ? Colors.white : GravoraTheme.charcoal,
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}

