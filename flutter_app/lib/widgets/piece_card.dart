import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../core/theme/gravora_theme.dart';
import '../models/generated_piece.dart';

class PieceCardWidget extends StatelessWidget {
  final PieceInfo piece;
  final bool isSelected;
  final VoidCallback onTap;

  const PieceCardWidget({
    super.key,
    required this.piece,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isSelected ? GravoraTheme.walnutBrown.withValues(alpha: 0.06) : GravoraTheme.surfaceWhite,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: isSelected ? GravoraTheme.walnutBrown : GravoraTheme.borderBeige,
            width: isSelected ? 1.5 : 1.0,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Top Row: ID Badge + Sheet
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: isSelected ? GravoraTheme.walnutBrown : const Color(0xFFEBE4D8),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    piece.pieceId,
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: isSelected ? Colors.white : GravoraTheme.walnutBrown,
                    ),
                  ),
                ),
                const Spacer(),
                Text(
                  'Sheet ${piece.sheetIndex?.toString().padLeft(2, '0') ?? '--'}',
                  style: GoogleFonts.inter(
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    color: GravoraTheme.textMuted,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 8),

            // Dimensions
            Text(
              '${piece.width.toStringAsFixed(1)} × ${piece.height.toStringAsFixed(1)} mm',
              style: GoogleFonts.inter(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: GravoraTheme.charcoal,
              ),
            ),

            const SizedBox(height: 2),

            // Joint Count
            Text(
              '${piece.slots.length} interlocking joints',
              style: GoogleFonts.inter(
                fontSize: 11,
                color: GravoraTheme.textMuted,
              ),
            ),

            const Spacer(),

            // Mating pieces tags (Clean single line with +N more)
            Row(
              children: [
                if (piece.slots.isEmpty)
                  Text(
                    'Standalone rib',
                    style: GoogleFonts.inter(fontSize: 10, color: GravoraTheme.textMuted),
                  )
                else ...[
                  ...piece.slots.take(2).map((slot) {
                    return Container(
                      margin: const EdgeInsets.only(right: 4),
                      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                      decoration: BoxDecoration(
                        color: GravoraTheme.cardBg,
                        borderRadius: BorderRadius.circular(3),
                        border: Border.all(color: GravoraTheme.borderBeige.withValues(alpha: 0.6)),
                      ),
                      child: Text(
                        '↔ ${slot.matingPieceId}',
                        style: const TextStyle(fontSize: 9, color: GravoraTheme.textMuted),
                      ),
                    );
                  }),
                  if (piece.slots.length > 2)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                      decoration: BoxDecoration(
                        color: GravoraTheme.cardBg,
                        borderRadius: BorderRadius.circular(3),
                      ),
                      child: Text(
                        '+${piece.slots.length - 2}',
                        style: const TextStyle(fontSize: 9, fontWeight: FontWeight.w600, color: GravoraTheme.walnutBrown),
                      ),
                    ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}
