import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../models/generated_piece.dart';
import '../core/theme/gravora_theme.dart';

class PieceSilhouetteWidget extends StatelessWidget {
  final PieceInfo piece;
  final double? width;
  final double? height;

  const PieceSilhouetteWidget({
    super.key,
    required this.piece,
    this.width,
    this.height,
  });

  @override
  Widget build(BuildContext context) {
    if (piece.svgD.isEmpty) {
      return Container(
        width: width ?? 160,
        height: height ?? 160,
        decoration: BoxDecoration(
          color: GravoraTheme.cardBg,
          borderRadius: BorderRadius.circular(6),
        ),
        child: const Center(child: Text('No silhouette')),
      );
    }

    // Calculate bounding box for SVG viewBox
    double minX = 0.0;
    double minY = 0.0;
    if (piece.boundaryPoints.isNotEmpty) {
      minX = piece.boundaryPoints.map((p) => p[0]).reduce(math.min);
      minY = piece.boundaryPoints.map((p) => p[1]).reduce(math.min);
    }

    final pWidth = math.max(10.0, piece.width);
    final pHeight = math.max(10.0, piece.height);
    final pad = 4.0;

    final svgXml = '''
<svg xmlns="http://www.w3.org/2000/svg" viewBox="${minX - pad} ${minY - pad} ${pWidth + pad * 2} ${pHeight + pad * 2}">
  <path d="${piece.svgD}" fill="#F4EDE2" stroke="#D93829" stroke-width="0.8" stroke-linejoin="round" stroke-linecap="round" />
</svg>
''';

    return Container(
      width: width,
      height: height,
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: const Color(0xFFFAF7F2),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: GravoraTheme.borderBeige.withValues(alpha: 0.8)),
      ),
      child: Center(
        child: SvgPicture.string(
          svgXml,
          fit: BoxFit.contain,
        ),
      ),
    );
  }
}

