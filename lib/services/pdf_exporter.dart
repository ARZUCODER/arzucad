import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../models/cad_document.dart';
import '../models/cad_entity.dart';
import '../models/cad_project.dart';
import 'autocad_bridge.dart';

class PdfExporter {
  static Future<String> export(CadProject project, String configuredDir,
      {String? filename}) async {
    final dir = await AutocadBridge.resolveDir(configuredDir);
    final name = (filename == null || filename.trim().isEmpty)
        ? 'arzucad'
        : filename.trim().replaceAll(RegExp(r'\.pdf$'), '');
    final path = p.join(dir, '$name.pdf');

    final pdf = pw.Document();
    final sheets =
        project.sheets.where((s) => s.document.entities.isNotEmpty).toList();
    final list = sheets.isEmpty ? [project.currentSheet] : sheets;

    for (final sheet in list) {
      await _addPage(pdf, sheet.document);
    }

    final bytes = await pdf.save();
    File(path).writeAsBytesSync(bytes);
    return path;
  }

  static Future<void> _addPage(pw.Document pdf, CadDocument doc) async {
    final ext = doc.extents();
    final pad = math.max(ext.width, ext.height) * 0.06 + 1;
    final dw = ext.width + pad * 2;
    final dh = ext.height + pad * 2;
    final aspect = dh == 0 ? 1.0 : dw / dh;

    const longMM = 820.0;
    double pwmm, phmm;
    if (aspect >= 1) {
      pwmm = longMM;
      phmm = longMM / aspect;
    } else {
      phmm = longMM;
      pwmm = longMM * aspect;
    }

    int pxW, pxH;
    if (aspect >= 1) {
      pxW = 3200;
      pxH = math.max(200, (3200 / aspect).round());
    } else {
      pxH = 3200;
      pxW = math.max(200, (3200 * aspect).round());
    }

    final png = await _renderPng(doc, pxW, pxH);
    final image = pw.MemoryImage(png);
    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat(
          pwmm * PdfPageFormat.mm,
          phmm * PdfPageFormat.mm,
          marginAll: 6 * PdfPageFormat.mm,
        ),
        build: (context) =>
            pw.Center(child: pw.Image(image, fit: pw.BoxFit.contain)),
      ),
    );
  }

  static Color _printColor(int aci) {
    switch (aci) {
      case 1:
        return const Color(0xFFD32F2F);
      case 2:
        return const Color(0xFF9A7B00);
      case 3:
        return const Color(0xFF2E7D32);
      case 4:
        return const Color(0xFF00838F);
      case 5:
        return const Color(0xFF1565C0);
      case 6:
        return const Color(0xFF8E24AA);
      default:
        return const Color(0xFF111111);
    }
  }

  static Future<Uint8List> _renderPng(CadDocument doc, int width, int height) async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    final w = width.toDouble();
    final h = height.toDouble();
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h), Paint()..color = Colors.white);

    final ext = doc.extents();
    final pad = math.max(ext.width, ext.height) * 0.08 + 1;
    final dw = ext.width + pad * 2;
    final dh = ext.height + pad * 2;
    final scale = math.min(w / dw, h / dh);

    double sx(double x) => (x - (ext.left - pad)) * scale + (w - dw * scale) / 2;
    double sy(double y) =>
        (ext.bottom + pad - y) * scale + (h - dh * scale) / 2;

    for (final e in doc.entities) {
      final color = _printColor(doc.layers[e.layer]?.color ?? 7);
      final paint = Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2;
      if (e is CadWall) {
        final fillPaint = Paint()
          ..color = color.withValues(alpha: 0.22)
          ..style = PaintingStyle.fill;
        for (final q in e.quads()) {
          final path = Path()
            ..moveTo(sx(q[0]), sy(q[1]))
            ..lineTo(sx(q[2]), sy(q[3]))
            ..lineTo(sx(q[4]), sy(q[5]))
            ..lineTo(sx(q[6]), sy(q[7]))
            ..close();
          canvas.drawPath(path, fillPaint);
          canvas.drawPath(path, paint);
        }
      } else if (e is CadLine) {
        canvas.drawLine(Offset(sx(e.x1), sy(e.y1)), Offset(sx(e.x2), sy(e.y2)), paint);
      } else if (e is CadCircle) {
        if (e.filled) {
          canvas.drawCircle(
              Offset(sx(e.cx), sy(e.cy)), e.r * scale, Paint()..color = color);
        }
        canvas.drawCircle(Offset(sx(e.cx), sy(e.cy)), e.r * scale, paint);
      } else if (e is CadArc) {
        final rect = Rect.fromCircle(
            center: Offset(sx(e.cx), sy(e.cy)), radius: e.r * scale);
        canvas.drawArc(rect, -e.startAngle * math.pi / 180,
            -(e.endAngle - e.startAngle) * math.pi / 180, false, paint);
      } else if (e is CadPolyline) {
        final path = Path();
        for (var i = 0; i < e.points.length; i++) {
          final o = Offset(sx(e.points[i].dx), sy(e.points[i].dy));
          i == 0 ? path.moveTo(o.dx, o.dy) : path.lineTo(o.dx, o.dy);
        }
        if (e.closed) path.close();
        if (e.filled) canvas.drawPath(path, Paint()..color = color);
        canvas.drawPath(path, paint);
      } else if (e is CadText) {
        _text(canvas, e.value, Offset(sx(e.x), sy(e.y)), color,
            math.max(11, e.height * scale));
      } else if (e is CadDimension) {
        _dimension(canvas, e, sx, sy);
      }
    }

    final picture = recorder.endRecording();
    final img = await picture.toImage(width, height);
    final bd = await img.toByteData(format: ui.ImageByteFormat.png);
    return bd!.buffer.asUint8List();
  }

  static void _dimension(Canvas canvas, CadDimension d,
      double Function(double) sx, double Function(double) sy) {
    final paint = Paint()
      ..color = const Color(0xFFD32F2F)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;
    final dx = d.x2 - d.x1;
    final dy = d.y2 - d.y1;
    final len = math.sqrt(dx * dx + dy * dy);
    if (len == 0) return;
    final nx = -dy / len * d.offset;
    final ny = dx / len * d.offset;
    final a = Offset(sx(d.x1 + nx), sy(d.y1 + ny));
    final b = Offset(sx(d.x2 + nx), sy(d.y2 + ny));
    canvas.drawLine(Offset(sx(d.x1), sy(d.y1)), a, paint);
    canvas.drawLine(Offset(sx(d.x2), sy(d.y2)), b, paint);
    canvas.drawLine(a, b, paint);
    _text(canvas, len.toStringAsFixed(0),
        Offset((a.dx + b.dx) / 2 - 14, (a.dy + b.dy) / 2 - 18),
        const Color(0xFFD32F2F), 16);
  }

  static void _text(Canvas canvas, String value, Offset at, Color color, double size) {
    final tp = TextPainter(
      text: TextSpan(text: value, style: TextStyle(color: color, fontSize: size)),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset(at.dx, at.dy - tp.height));
  }
}
