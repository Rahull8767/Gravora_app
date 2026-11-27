import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../core/theme/gravora_theme.dart';

class GravoraHeader extends StatelessWidget {
  final int currentStep;
  final bool isBackendOnline;
  final VoidCallback? onReset;
  final VoidCallback? onOpenCalibration;

  const GravoraHeader({
    super.key,
    required this.currentStep,
    required this.isBackendOnline,
    this.onReset,
    this.onOpenCalibration,
  });

  static const List<String> stepNames = [
    'IMPORT',
    'SIZE',
    'MATERIAL',
    'ANALYZE',
    'GENERATE',
    'PREVIEW',
    'EXPORT',
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 20),
      decoration: const BoxDecoration(
        color: GravoraTheme.surfaceWhite,
        border: Border(
          bottom: BorderSide(color: GravoraTheme.borderBeige, width: 1),
        ),
      ),
      child: Column(
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 16,
            runSpacing: 12,
            children: [
              // Brand Wordmark
              InkWell(
                onTap: onReset,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'GRAVORA',
                      style: GoogleFonts.cormorantGaramond(
                        fontSize: 26,
                        fontWeight: FontWeight.w700,
                        color: GravoraTheme.walnutBrown,
                        letterSpacing: 3.0,
                      ),
                    ),
                    Text(
                      'MODEL GENERATOR • 3D → LASER-CUT KIT',
                      style: GoogleFonts.inter(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        color: GravoraTheme.textMuted,
                        letterSpacing: 1.2,
                      ),
                    ),
                  ],
                ),
              ),

              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Calibration Tool Shortcut
                  TextButton.icon(
                    onPressed: onOpenCalibration,
                    icon: const Icon(Icons.straighten, size: 16, color: GravoraTheme.mutedBrass),
                    label: Text(
                      'Slot Calibration',
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: GravoraTheme.walnutBrown,
                      ),
                    ),
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      backgroundColor: GravoraTheme.cardBg,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(4),
                        side: const BorderSide(color: GravoraTheme.borderBeige),
                      ),
                    ),
                  ),

                  const SizedBox(width: 12),

                  // Backend Status Badge
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: isBackendOnline
                          ? GravoraTheme.validGreen.withOpacity(0.08)
                          : GravoraTheme.warningAmber.withOpacity(0.08),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: isBackendOnline
                            ? GravoraTheme.validGreen.withOpacity(0.3)
                            : GravoraTheme.warningAmber.withOpacity(0.3),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 7,
                          height: 7,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: isBackendOnline
                                ? GravoraTheme.validGreen
                                : GravoraTheme.warningAmber,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          isBackendOnline ? 'Engine Online' : 'Connecting Engine...',
                          style: GoogleFonts.inter(
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                            color: isBackendOnline
                                ? GravoraTheme.validGreen
                                : GravoraTheme.warningAmber,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),

          const SizedBox(height: 20),

          // Workflow Stepper Indicator
          Row(
            children: List.generate(stepNames.length, (idx) {
              final isPassed = idx < currentStep;
              final isCurrent = idx == currentStep;
              final color = isCurrent
                  ? GravoraTheme.walnutBrown
                  : (isPassed ? GravoraTheme.mutedBrass : GravoraTheme.borderBeige);

              return Expanded(
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            height: 3,
                            color: color,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            stepNames[idx],
                            style: GoogleFonts.inter(
                              fontSize: 10,
                              fontWeight: isCurrent ? FontWeight.w700 : FontWeight.w500,
                              color: isCurrent
                                  ? GravoraTheme.charcoal
                                  : (isPassed ? GravoraTheme.walnutBrown : GravoraTheme.textMuted.withOpacity(0.5)),
                              letterSpacing: 0.8,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (idx < stepNames.length - 1)
                      const SizedBox(width: 8),
                  ],
                ),
              );
            }),
          ),
        ],
      ),
    );
  }
}

