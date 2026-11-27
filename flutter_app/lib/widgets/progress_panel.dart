import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../core/theme/gravora_theme.dart';

class ProgressPanelWidget extends StatelessWidget {
  final int progress;
  final String status;
  final String message;

  const ProgressPanelWidget({
    super.key,
    required this.progress,
    required this.status,
    required this.message,
  });

  static const List<Map<String, dynamic>> milestones = [
    {'id': 'loading_mesh', 'label': 'Loading and validating 3D mesh', 'threshold': 10},
    {'id': 'scaling_model', 'label': 'Scaling model to target physical dimensions', 'threshold': 22},
    {'id': 'analyzing_geometry', 'label': 'Analyzing curvature and structural density', 'threshold': 35},
    {'id': 'planning_slices', 'label': 'Determining automatic slice count and spacing', 'threshold': 45},
    {'id': 'generating_slices', 'label': 'Generating 2D cross-section slices', 'threshold': 58},
    {'id': 'creating_joints', 'label': 'Creating interlocking half-lap joints & chamfers', 'threshold': 70},
    {'id': 'validating_pieces', 'label': 'Validating laser manufacturability & clearances', 'threshold': 82},
    {'id': 'nesting', 'label': 'Nesting pieces onto 150 × 150 mm laser sheets', 'threshold': 90},
    {'id': 'preparing_svg', 'label': 'Preparing production SVG files & assembly manual', 'threshold': 96},
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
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
                'GENERATING LASER ASSEMBLY KIT',
                style: GoogleFonts.cormorantGaramond(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: GravoraTheme.walnutBrown,
                  letterSpacing: 1.0,
                ),
              ),
              const Spacer(),
              Text(
                '$progress%',
                style: GoogleFonts.inter(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: GravoraTheme.walnutBrown,
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),

          // Progress Bar
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: progress / 100.0,
              minHeight: 8,
              backgroundColor: GravoraTheme.borderBeige,
              valueColor: const AlwaysStoppedAnimation<Color>(GravoraTheme.walnutBrown),
            ),
          ),

          const SizedBox(height: 12),

          Text(
            message.isNotEmpty ? message : 'Processing geometry...',
            style: GoogleFonts.inter(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: GravoraTheme.charcoal,
            ),
          ),

          const SizedBox(height: 28),
          const Divider(),
          const SizedBox(height: 16),

          Text(
            'PIPELINE MILESTONES',
            style: GoogleFonts.inter(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: GravoraTheme.textMuted,
              letterSpacing: 1.0,
            ),
          ),

          const SizedBox(height: 16),

          // Milestone list
          Column(
            children: milestones.map((m) {
              final threshold = m['threshold'] as int;
              final isDone = progress >= threshold;
              final isCurrent = !isDone && (progress >= threshold - 12);

              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(
                  children: [
                    if (isDone)
                      const Icon(Icons.check_circle, size: 18, color: GravoraTheme.validGreen)
                    else if (isCurrent)
                      const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          valueColor: AlwaysStoppedAnimation<Color>(GravoraTheme.walnutBrown),
                        ),
                      )
                    else
                      Icon(Icons.radio_button_unchecked, size: 18, color: GravoraTheme.borderBeige),

                    const SizedBox(width: 14),

                    Text(
                      m['label'] as String,
                      style: GoogleFonts.inter(
                        fontSize: 13,
                        fontWeight: isCurrent ? FontWeight.w600 : FontWeight.w400,
                        color: isDone
                            ? GravoraTheme.charcoal
                            : (isCurrent ? GravoraTheme.walnutBrown : GravoraTheme.textMuted.withOpacity(0.5)),
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}

