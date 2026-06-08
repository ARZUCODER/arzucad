import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/cad_document.dart';
import '../../models/cad_entity.dart';
import '../../providers/providers.dart';
import '../../theme/app_theme.dart';

class CadCanvas extends ConsumerStatefulWidget {
  const CadCanvas({super.key});

  @override
  ConsumerState<CadCanvas> createState() => _CadCanvasState();
}

class _CadCanvasState extends ConsumerState<CadCanvas> {
  final _controller = TransformationController();
  int _lastCount = -1;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cad = ref.watch(cadProvider);
    final count = cad.document.entities.length;
    if (count != _lastCount) {
      _lastCount = count;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _controller.value = Matrix4.identity();
      });
    }
    return ClipRect(
      child: Stack(
        children: [
          InteractiveViewer(
            transformationController: _controller,
            maxScale: 40,
            minScale: 0.05,
            boundaryMargin: const EdgeInsets.all(2000),
            child: SizedBox.expand(
              child: CustomPaint(
                painter: _CadPainter(cad.document),
              ),
            ),
          ),
          Positioned(
            left: 12,
            bottom: 12,
            child: Tooltip(
              message: 'Markazlash',
              child: Material(
                color: AppTheme.surface,
                borderRadius: BorderRadius.circular(8),
                child: InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: () => _controller.value = Matrix4.identity(),
                  child: Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppTheme.border),
                    ),
                    child: const Icon(Icons.center_focus_strong,
                        size: 18, color: AppTheme.text),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CadPainter extends CustomPainter {
  final CadDocument doc;
  _CadPainter(this.doc);

  static Color aci(int c) {
    switch (c) {
      case 1:
        return const Color(0xFFFF4D4D);
      case 2:
        return const Color(0xFFFFE14D);
      case 3:
        return const Color(0xFF4DFF7A);
      case 4:
        return const Color(0xFF4DF0FF);
      case 5:
        return const Color(0xFF5B8CFF);
      case 6:
        return const Color(0xFFFF6BE5);
      default:
        return AppTheme.text;
    }
  }

  Color _colorFor(CadEntity e) {
    final layer = doc.layers[e.layer];
    return aci(layer?.color ?? 7);
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0xFF0A0E14));

    final ext = doc.extents();
    final pad = math.max(ext.width, ext.height) * 0.12 + 1;
    final w = ext.width + pad * 2;
    final h = ext.height + pad * 2;
    final scale = math.min(size.width / w, size.height / h);

    double sx(double x) =>
        (x - (ext.left - pad)) * scale + (size.width - w * scale) / 2;
    double sy(double y) =>
        (ext.bottom + pad - y) * scale + (size.height - h * scale) / 2;

    _grid(canvas, size, ext, sx, sy);

    for (final e in doc.entities) {
      final paint = Paint()
        ..color = _colorFor(e)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4;
      if (e is CadWall) {
        _wall(canvas, e, sx, sy, _colorFor(e));
      } else if (e is CadLine) {
        canvas.drawLine(Offset(sx(e.x1), sy(e.y1)), Offset(sx(e.x2), sy(e.y2)), paint);
      } else if (e is CadCircle) {
        if (e.filled) {
          canvas.drawCircle(Offset(sx(e.cx), sy(e.cy)), e.r * scale,
              Paint()..color = _colorFor(e));
        }
        canvas.drawCircle(Offset(sx(e.cx), sy(e.cy)), e.r * scale, paint);
      } else if (e is CadArc) {
        final rect = Rect.fromCircle(
            center: Offset(sx(e.cx), sy(e.cy)), radius: e.r * scale);
        final start = -e.startAngle * math.pi / 180;
        var sweep = -(e.endAngle - e.startAngle) * math.pi / 180;
        canvas.drawArc(rect, start, sweep, false, paint);
      } else if (e is CadPolyline) {
        final path = Path();
        for (var i = 0; i < e.points.length; i++) {
          final p = Offset(sx(e.points[i].dx), sy(e.points[i].dy));
          if (i == 0) {
            path.moveTo(p.dx, p.dy);
          } else {
            path.lineTo(p.dx, p.dy);
          }
        }
        if (e.closed) path.close();
        if (e.filled) {
          canvas.drawPath(path, Paint()..color = _colorFor(e));
        }
        canvas.drawPath(path, paint);
      } else if (e is CadText) {
        _text(canvas, e.value, Offset(sx(e.x), sy(e.y)),
            _colorFor(e), math.max(9, e.height * scale));
      } else if (e is CadDimension) {
        _dimension(canvas, e, sx, sy, scale);
      }
    }
  }

  void _dimension(Canvas canvas, CadDimension d, double Function(double) sx,
      double Function(double) sy, double scale) {
    final paint = Paint()
      ..color = aci(1)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    final wdx = d.x2 - d.x1;
    final wdy = d.y2 - d.y1;
    final wlen = math.sqrt(wdx * wdx + wdy * wdy);
    if (wlen == 0) return;
    final nx = -wdy / wlen * d.offset;
    final ny = wdx / wlen * d.offset;

    final p1 = Offset(sx(d.x1), sy(d.y1));
    final p2 = Offset(sx(d.x2), sy(d.y2));
    final a = Offset(sx(d.x1 + nx), sy(d.y1 + ny));
    final b = Offset(sx(d.x2 + nx), sy(d.y2 + ny));

    final extDir1 = _unit(a - p1);
    final extDir2 = _unit(b - p2);
    canvas.drawLine(p1 + extDir1 * 4, a + extDir1 * 6, paint);
    canvas.drawLine(p2 + extDir2 * 4, b + extDir2 * 6, paint);
    canvas.drawLine(a, b, paint);

    final along = _unit(b - a);
    final slash = _unit(Offset(along.dx + along.dy, along.dy - along.dx)) * 7;
    canvas.drawLine(a - slash, a + slash, paint);
    canvas.drawLine(b - slash, b + slash, paint);

    final mid = Offset((a.dx + b.dx) / 2, (a.dy + b.dy) / 2);
    final outward = _unit(Offset(a.dx - p1.dx, a.dy - p1.dy));
    var angle = math.atan2(b.dy - a.dy, b.dx - a.dx);
    if (angle > math.pi / 2 || angle < -math.pi / 2) angle += math.pi;
    final label = wlen.toStringAsFixed(0);
    final tp = TextPainter(
      text: TextSpan(
          text: label, style: const TextStyle(color: Color(0xFFFF8A8A), fontSize: 11)),
      textDirection: TextDirection.ltr,
    )..layout();
    canvas.save();
    canvas.translate(mid.dx + outward.dx * 9, mid.dy + outward.dy * 9);
    canvas.rotate(angle);
    tp.paint(canvas, Offset(-tp.width / 2, -tp.height - 1));
    canvas.restore();
  }

  Offset _unit(Offset v) {
    final m = v.distance;
    return m == 0 ? Offset.zero : Offset(v.dx / m, v.dy / m);
  }

  void _wall(Canvas canvas, CadWall wall, double Function(double) sx,
      double Function(double) sy, Color color) {
    final fill = Paint()
      ..color = color.withValues(alpha: 0.20)
      ..style = PaintingStyle.fill;
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;
    for (final q in wall.quads()) {
      final path = Path()
        ..moveTo(sx(q[0]), sy(q[1]))
        ..lineTo(sx(q[2]), sy(q[3]))
        ..lineTo(sx(q[4]), sy(q[5]))
        ..lineTo(sx(q[6]), sy(q[7]))
        ..close();
      canvas.drawPath(path, fill);
      canvas.drawPath(path, stroke);
    }
  }

  void _text(Canvas canvas, String value, Offset at, Color color, double size) {
    final tp = TextPainter(
      text: TextSpan(
          text: value, style: TextStyle(color: color, fontSize: size.clamp(8, 40))),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset(at.dx, at.dy - tp.height));
  }

  void _grid(Canvas canvas, Size size, Rect ext, double Function(double) sx,
      double Function(double) sy) {
    final paint = Paint()
      ..color = const Color(0xFF161C26)
      ..strokeWidth = 1;
    final axis = Paint()
      ..color = const Color(0xFF243042)
      ..strokeWidth = 1;
    final span = math.max(ext.width, ext.height);
    if (span <= 0) return;
    var step = math.pow(10, (math.log(span / 6) / math.ln10).floor()).toDouble();
    if (step <= 0) step = 1;
    final startX = (ext.left / step).floor() * step;
    final endX = (ext.right / step).ceil() * step;
    for (var x = startX; x <= endX + step * 2; x += step) {
      final p = sx(x);
      canvas.drawLine(Offset(p, 0), Offset(p, size.height),
          x.abs() < step / 2 ? axis : paint);
    }
    final startY = (ext.bottom / step).floor() * step;
    final endY = (ext.top / step).ceil() * step;
    for (var y = startY; y <= endY + step * 2; y += step) {
      final p = sy(y);
      canvas.drawLine(Offset(0, p), Offset(size.width, p),
          y.abs() < step / 2 ? axis : paint);
    }
  }

  @override
  bool shouldRepaint(covariant _CadPainter old) => true;
}
