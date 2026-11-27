import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../core/theme/gravora_theme.dart';
import '../models/model_info.dart';
import '../models/generated_piece.dart';

enum ViewMode3D {
  mesh,
  slices,
  combined,
}

class Model3DViewer extends StatefulWidget {
  final MeshInfo? meshInfo;
  final List<PieceInfo>? pieces;
  final double targetHeight;
  final int? sliceCount;
  final bool showSlices;

  const Model3DViewer({
    super.key,
    this.meshInfo,
    this.pieces,
    this.targetHeight = 150.0,
    this.sliceCount,
    this.showSlices = true,
  });

  @override
  State<Model3DViewer> createState() => _Model3DViewerState();
}

class _Model3DViewerState extends State<Model3DViewer> {
  double _rotX = 0.35;
  double _rotY = -0.65;
  double _zoom = 1.0;
  ViewMode3D _viewMode = ViewMode3D.combined;
  bool _showWireframe = false;

  @override
  void initState() {
    super.initState();
    if (widget.pieces != null && widget.pieces!.isNotEmpty) {
      _viewMode = ViewMode3D.combined;
    } else {
      _viewMode = ViewMode3D.mesh;
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        return GestureDetector(
          onPanUpdate: (details) {
            setState(() {
              _rotY += details.delta.dx * 0.01;
              _rotX = (_rotX - details.delta.dy * 0.01).clamp(-math.pi / 2.2, math.pi / 2.2);
            });
          },
          child: Container(
            width: constraints.maxWidth,
            height: constraints.maxHeight,
            decoration: BoxDecoration(
              color: const Color(0xFF191614),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: GravoraTheme.borderBeige.withValues(alpha: 0.3)),
            ),
            child: Stack(
              children: [
                // 3D Canvas
                CustomPaint(
                  size: Size(constraints.maxWidth, constraints.maxHeight),
                  painter: _Mesh3DPainter(
                    rotX: _rotX,
                    rotY: _rotY,
                    zoom: _zoom,
                    meshInfo: widget.meshInfo,
                    pieces: widget.pieces,
                    targetHeight: widget.targetHeight,
                    sliceCount: widget.sliceCount ?? 16,
                    viewMode: _viewMode,
                    showWireframe: _showWireframe,
                  ),
                ),

                // View Mode Toggle (3D Mesh / Slices / Combined)
                Positioned(
                  top: 16,
                  right: 16,
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.7),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: Colors.white12),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _modeButton('3D Model', ViewMode3D.mesh),
                        _modeButton('Slices', ViewMode3D.slices),
                        _modeButton('Assembly', ViewMode3D.combined),
                        if (_viewMode == ViewMode3D.mesh) ...[
                          Container(
                            width: 1,
                            height: 16,
                            color: Colors.white24,
                            margin: const EdgeInsets.symmetric(horizontal: 6),
                          ),
                          _wireframeButton(),
                        ],
                      ],
                    ),
                  ),
                ),

                // Controls Overlay (Zoom / Reset)
                Positioned(
                  bottom: 16,
                  right: 16,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.7),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: Colors.white12),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.remove, size: 16, color: Colors.white70),
                          onPressed: () => setState(() => _zoom = (_zoom - 0.15).clamp(0.4, 3.0)),
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                        ),
                        Text(
                          '${(_zoom * 100).toInt()}%',
                          style: const TextStyle(color: Colors.white70, fontSize: 11),
                        ),
                        IconButton(
                          icon: const Icon(Icons.add, size: 16, color: Colors.white70),
                          onPressed: () => setState(() => _zoom = (_zoom + 0.15).clamp(0.4, 3.0)),
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                        ),
                        const SizedBox(width: 8),
                        IconButton(
                          icon: const Icon(Icons.refresh, size: 16, color: Colors.white70),
                          onPressed: () => setState(() {
                            _rotX = 0.35;
                            _rotY = -0.65;
                            _zoom = 1.0;
                          }),
                          tooltip: 'Reset View',
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                        ),
                      ],
                    ),
                  ),
                ),

                // Coordinate / Dimension HUD
                Positioned(
                  top: 16,
                  left: 16,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.7),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: Colors.white12),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 8,
                              height: 8,
                              decoration: const BoxDecoration(
                                shape: BoxShape.circle,
                                color: GravoraTheme.mutedBrass,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              widget.meshInfo?.fileName ?? '3D MODEL VIEW',
                              style: const TextStyle(
                                color: GravoraTheme.mutedBrass,
                                fontSize: 11,
                                letterSpacing: 0.8,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Height: ${widget.targetHeight.toStringAsFixed(1)} mm',
                          style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w500),
                        ),
                        if (widget.meshInfo != null && widget.meshInfo!.trianglesCount > 0)
                          Text(
                            'Mesh: ${widget.meshInfo!.trianglesCount} Triangles  •  Drag to rotate',
                            style: const TextStyle(color: Colors.white54, fontSize: 10),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _modeButton(String label, ViewMode3D mode) {
    final isSelected = _viewMode == mode;
    return InkWell(
      onTap: () => setState(() => _viewMode = mode),
      borderRadius: BorderRadius.circular(4),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: isSelected ? GravoraTheme.walnutBrown : Colors.transparent,
          borderRadius: BorderRadius.circular(4),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isSelected ? Colors.white : Colors.white60,
            fontSize: 11,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
          ),
        ),
      ),
    );
  }

  Widget _wireframeButton() {
    return Tooltip(
      message: _showWireframe ? 'Switch to Smooth Surface' : 'Show Polygon Facets',
      child: InkWell(
        onTap: () => setState(() => _showWireframe = !_showWireframe),
        borderRadius: BorderRadius.circular(4),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
          decoration: BoxDecoration(
            color: _showWireframe ? GravoraTheme.mutedBrass.withValues(alpha: 0.3) : Colors.transparent,
            borderRadius: BorderRadius.circular(4),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                _showWireframe ? Icons.grid_4x4 : Icons.auto_awesome,
                size: 13,
                color: _showWireframe ? GravoraTheme.mutedBrass : Colors.white70,
              ),
              const SizedBox(width: 4),
              Text(
                _showWireframe ? 'Facets' : 'Smooth',
                style: TextStyle(
                  color: _showWireframe ? GravoraTheme.mutedBrass : Colors.white70,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Mesh3DPainter extends CustomPainter {
  final double rotX;
  final double rotY;
  final double zoom;
  final MeshInfo? meshInfo;
  final List<PieceInfo>? pieces;
  final double targetHeight;
  final int sliceCount;
  final ViewMode3D viewMode;
  final bool showWireframe;

  _Mesh3DPainter({
    required this.rotX,
    required this.rotY,
    required this.zoom,
    this.meshInfo,
    this.pieces,
    required this.targetHeight,
    required this.sliceCount,
    required this.viewMode,
    this.showWireframe = false,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height / 2 + 40;

    // Bed Grid at ground Z = 0 (150 x 150 mm)
    final scale = (math.min(size.width, size.height) / 260.0) * zoom;
    _drawBed(canvas, scale, cx, cy);

    // Calculate scale factor relative to original model height
    double scaleFactor = 1.0;
    if (meshInfo != null && meshInfo!.originalDimensions.height > 0) {
      scaleFactor = targetHeight / meshInfo!.originalDimensions.height;
    }

    // 1. Render Actual 3D Mesh Triangles (Shaded Surface)
    final shouldDrawMesh = (viewMode == ViewMode3D.mesh || viewMode == ViewMode3D.combined);
    if (shouldDrawMesh && meshInfo != null && meshInfo!.previewVertices.isNotEmpty) {
      _drawShadedMesh(canvas, scale, scaleFactor, cx, cy);
    }

    // 2. Render Actual 2D/3D Slices
    final shouldDrawSlices = (viewMode == ViewMode3D.slices || viewMode == ViewMode3D.combined);
    if (shouldDrawSlices) {
      if (pieces != null && pieces!.isNotEmpty) {
        _drawActualSliceContours(canvas, scale, scaleFactor, cx, cy);
      } else {
        _drawGenericSlices(canvas, scale, cx, cy);
      }
    }
  }

  void _drawBed(Canvas canvas, double scale, double cx, double cy) {
    final gridPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.06)
      ..strokeWidth = 1.0;

    final bedBorderPaint = Paint()
      ..color = GravoraTheme.mutedBrass.withValues(alpha: 0.4)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;

    const bedHalf = 75.0; // 150 mm total width
    final bedCorners = [
      [-bedHalf, -bedHalf, 0.0],
      [bedHalf, -bedHalf, 0.0],
      [bedHalf, bedHalf, 0.0],
      [-bedHalf, bedHalf, 0.0],
    ];

    final projBed = bedCorners.map((pt) => _project(pt[0], pt[1], pt[2], scale, cx, cy)).toList();
    final bedPath = Path()..moveTo(projBed[0].dx, projBed[0].dy);
    for (int i = 1; i < projBed.length; i++) {
      bedPath.lineTo(projBed[i].dx, projBed[i].dy);
    }
    bedPath.close();

    canvas.drawPath(bedPath, Paint()..color = Colors.white.withValues(alpha: 0.015));
    canvas.drawPath(bedPath, bedBorderPaint);

    for (double i = -bedHalf; i <= bedHalf; i += 25.0) {
      final p1 = _project(i, -bedHalf, 0.0, scale, cx, cy);
      final p2 = _project(i, bedHalf, 0.0, scale, cx, cy);
      canvas.drawLine(p1, p2, gridPaint);

      final p3 = _project(-bedHalf, i, 0.0, scale, cx, cy);
      final p4 = _project(bedHalf, i, 0.0, scale, cx, cy);
      canvas.drawLine(p3, p4, gridPaint);
    }
  }

  void _drawShadedMesh(Canvas canvas, double scale, double scaleFactor, double cx, double cy) {
    final verts = meshInfo!.previewVertices;
    final faces = meshInfo!.previewFaces;
    if (verts.isEmpty || faces.isEmpty) return;

    // Transform and project all vertices
    final projected = <Offset>[];
    final rotated3D = <List<double>>[];

    for (final v in verts) {
      final wx = v[0] * scaleFactor;
      final wy = v[1] * scaleFactor;
      final wz = v[2] * scaleFactor;
      final r = _rotate3D(wx, wy, wz);
      rotated3D.add(r);
      projected.add(Offset(cx + r[0] * scale, cy - r[2] * scale));
    }

    // Direction vector towards light source (from top-front-left)
    const lx = -0.35;
    const ly = -0.75;
    const lz = 0.55;
    final lLen = math.sqrt(lx * lx + ly * ly + lz * lz);
    final nlx = lx / lLen;
    final nly = ly / lLen;
    final nlz = lz / lLen;

    final isCombined = (viewMode == ViewMode3D.combined);
    final isSolid = (viewMode == ViewMode3D.mesh);

    // Build face list with accurate 3D depth and normal calculation
    final faceList = <_FaceDepth>[];
    for (int i = 0; i < faces.length; i++) {
      final f = faces[i];
      if (f.length < 3) continue;
      final i0 = f[0];
      final i1 = f[1];
      final i2 = f[2];
      if (i0 >= rotated3D.length || i1 >= rotated3D.length || i2 >= rotated3D.length) continue;

      final p0 = rotated3D[i0];
      final p1 = rotated3D[i1];
      final p2 = rotated3D[i2];

      // Depth along camera viewing axis (r[1] = Y)
      final avgDepth = (p0[1] + p1[1] + p2[1]) / 3.0;

      // Normal vector in view space: A x B
      final ax = p1[0] - p0[0];
      final ay = p1[1] - p0[1];
      final az = p1[2] - p0[2];
      final bx = p2[0] - p0[0];
      final by = p2[1] - p0[1];
      final bz = p2[2] - p0[2];

      final nx = ay * bz - az * by;
      final ny = az * bx - ax * bz;
      final nz = ax * by - ay * bx;

      // Backface culling: in camera space looking along +Y, front-facing triangles have ny < 0
      // If rendering in solid 3D Model mode, cull backfaces to prevent see-through overlapping shards
      if (isSolid && ny >= 0) continue;

      final len = math.sqrt(nx * nx + ny * ny + nz * nz);
      if (len > 0) {
        final normX = nx / len;
        final normY = ny / len;
        final normZ = nz / len;
        final dot = normX * nlx + normY * nly + normZ * nlz;

        // Specular reflection half-vector for curved depth glint
        const hx = -0.19;
        const hy = -0.91;
        const hz = 0.36;
        final sDot = math.max(0.0, normX * hx + normY * hy + normZ * hz);
        faceList.add(_FaceDepth(i0, i1, i2, avgDepth, dot, sDot));
      }
    }

    // Painter's Algorithm: Sort back-to-front (largest depth/distance drawn first)
    faceList.sort((a, b) => b.depth.compareTo(a.depth));

    final baseAlpha = isCombined ? 0.35 : 1.0;
    final fillPaint = Paint()..style = PaintingStyle.fill;
    final strokePaint = Paint()
      ..color = Colors.black.withValues(alpha: 0.18)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.5;
    final path = Path();

    for (final fd in faceList) {
      // Lambertian diffuse + specular highlight + ambient
      final diffuse = math.max(0.0, fd.normalDot);
      final spec = math.pow(fd.specDot, 18).toDouble() * 0.35;
      final intensity = (0.28 + 0.65 * diffuse + spec).clamp(0.2, 1.0);

      // Warm wooden tone: polished walnut / beechwood gradient
      final r = (195 * intensity + 25 + spec * 45).toInt().clamp(35, 255);
      final g = (150 * intensity + 20 + spec * 40).toInt().clamp(25, 240);
      final b = (105 * intensity + 15 + spec * 30).toInt().clamp(20, 210);

      fillPaint.color = Color.fromARGB(
        (255 * baseAlpha).toInt(),
        r,
        g,
        b,
      );

      final p0 = projected[fd.v0];
      final p1 = projected[fd.v1];
      final p2 = projected[fd.v2];

      path.reset();
      path.moveTo(p0.dx, p0.dy);
      path.lineTo(p1.dx, p1.dy);
      path.lineTo(p2.dx, p2.dy);
      path.close();

      canvas.drawPath(path, fillPaint);

      // Wireframe facet lines only when explicitly toggled on by user
      if (isSolid && showWireframe) {
        canvas.drawPath(path, strokePaint);
      }
    }
  }

  void _drawActualSliceContours(Canvas canvas, double scale, double scaleFactor, double cx, double cy) {
    for (final piece in pieces!) {
      if (piece.contour3D.length < 3) continue;

      final isPrimary = piece.axis == 'X';
      final sliceFillPaint = Paint()
        ..color = isPrimary
            ? const Color(0xFFD93829).withValues(alpha: 0.3)
            : const Color(0xFFB58A4A).withValues(alpha: 0.35)
        ..style = PaintingStyle.fill;

      final sliceEdgePaint = Paint()
        ..color = isPrimary
            ? const Color(0xFFD93829).withValues(alpha: 0.85)
            : const Color(0xFFB58A4A).withValues(alpha: 0.9)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4;

      final path = Path();
      bool first = true;

      for (final pt in piece.contour3D) {
        final p = _project(pt[0], pt[1], pt[2], scale, cx, cy);
        if (first) {
          path.moveTo(p.dx, p.dy);
          first = false;
        } else {
          path.lineTo(p.dx, p.dy);
        }
      }
      path.close();

      canvas.drawPath(path, sliceFillPaint);
      canvas.drawPath(path, sliceEdgePaint);
    }
  }

  void _drawGenericSlices(Canvas canvas, double scale, double cx, double cy) {
    double mw = 80.0;
    double md = 60.0;
    double mh = targetHeight;
    if (meshInfo != null) {
      final orig = meshInfo!.originalDimensions;
      if (orig.height > 0) {
        final ratio = targetHeight / orig.height;
        mw = orig.width * ratio;
        md = orig.depth * ratio;
      }
    }

    final slicePlanePaintX = Paint()
      ..color = const Color(0xFFD93829).withValues(alpha: 0.25)
      ..style = PaintingStyle.fill;
    final sliceEdgePaintX = Paint()
      ..color = const Color(0xFFD93829).withValues(alpha: 0.6)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    final nPrim = math.max(4, sliceCount ~/ 2);
    final xStep = mw / (nPrim + 1);

    for (int i = 1; i <= nPrim; i++) {
      final x = -mw / 2 + i * xStep;
      final pA = _project(x, -md / 2, 0.0, scale, cx, cy);
      final pB = _project(x, md / 2, 0.0, scale, cx, cy);
      final pC = _project(x, md / 2, mh, scale, cx, cy);
      final pD = _project(x, -md / 2, mh, scale, cx, cy);

      final poly = Path()
        ..moveTo(pA.dx, pA.dy)
        ..lineTo(pB.dx, pB.dy)
        ..lineTo(pC.dx, pC.dy)
        ..lineTo(pD.dx, pD.dy)
        ..close();

      canvas.drawPath(poly, slicePlanePaintX);
      canvas.drawPath(poly, sliceEdgePaintX);
    }
  }

  List<double> _rotate3D(double x, double y, double z) {
    final cosY = math.cos(rotY);
    final sinY = math.sin(rotY);
    final x1 = x * cosY + y * sinY;
    final y1 = -x * sinY + y * cosY;

    final cosX = math.cos(rotX);
    final sinX = math.sin(rotX);
    final z2 = y1 * sinX + z * cosX;
    final y2 = y1 * cosX - z * sinX;

    return [x1, y2, z2];
  }

  Offset _project(double x, double y, double z, double scale, double cx, double cy) {
    final r = _rotate3D(x, y, z);
    return Offset(cx + r[0] * scale, cy - r[2] * scale);
  }

  @override
  bool shouldRepaint(covariant _Mesh3DPainter oldDelegate) {
    return oldDelegate.rotX != rotX ||
        oldDelegate.rotY != rotY ||
        oldDelegate.zoom != zoom ||
        oldDelegate.targetHeight != targetHeight ||
        oldDelegate.sliceCount != sliceCount ||
        oldDelegate.viewMode != viewMode ||
        oldDelegate.pieces != pieces ||
        oldDelegate.meshInfo != meshInfo ||
        oldDelegate.showWireframe != showWireframe;
  }
}

class _FaceDepth {
  final int v0;
  final int v1;
  final int v2;
  final double depth;
  final double normalDot;
  final double specDot;

  _FaceDepth(this.v0, this.v1, this.v2, this.depth, this.normalDot, this.specDot);
}
