import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui';

import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'dart:io';

import '../models/app_config.dart';
import '../models/cad_document.dart';
import '../models/cad_entity.dart';
import '../models/cad_project.dart';
import '../models/tool_call.dart';
import 'autocad_bridge.dart';

class CadExecutor {
  final CadProject project;
  final void Function() onChange;

  CadExecutor(this.project, this.onChange);

  CadDocument get doc => project.current;

  double _d(Map<String, Object?> a, String k, [double def = 0]) {
    final v = a[k];
    if (v is num) return v.toDouble();
    if (v is String) return double.tryParse(v.trim()) ?? def;
    return def;
  }

  int _i(Map<String, Object?> a, String k, [int def = 0]) {
    final v = a[k];
    if (v is num) return v.toInt();
    if (v is String) return int.tryParse(v.trim()) ?? def;
    return def;
  }

  String _layer(Map<String, Object?> a) {
    final v = a['layer'];
    if (v is String && v.trim().isNotEmpty) {
      doc.layers.putIfAbsent(v.trim(), () => CadLayer(v.trim(), 7));
      return v.trim();
    }
    return doc.currentLayer;
  }

  Future<ToolResult> invoke(
    String name,
    Map<String, Object?> args, {
    required AppConfig config,
    bool Function()? isCancelled,
  }) async {
    try {
      switch (name) {
        case 'set_layer':
          final n = (args['name'] as String?)?.trim() ?? '0';
          final c = _i(args, 'color', 7).clamp(1, 255);
          doc.setLayer(n, c);
          onChange();
          return ToolResult(ok: true, output: 'Layer "$n" active (color $c).');

        case 'draw_line':
          doc.add(CadLine(_d(args, 'x1'), _d(args, 'y1'), _d(args, 'x2'),
              _d(args, 'y2'),
              layer: _layer(args)));
          onChange();
          return const ToolResult(ok: true, output: 'Line added.');

        case 'draw_circle':
          doc.add(CadCircle(_d(args, 'cx'), _d(args, 'cy'), _d(args, 'radius'),
              layer: _layer(args)));
          onChange();
          return const ToolResult(ok: true, output: 'Circle added.');

        case 'draw_arc':
          doc.add(CadArc(_d(args, 'cx'), _d(args, 'cy'), _d(args, 'radius'),
              _d(args, 'start_angle'), _d(args, 'end_angle'),
              layer: _layer(args)));
          onChange();
          return const ToolResult(ok: true, output: 'Arc added.');

        case 'draw_rectangle':
          final x = _d(args, 'x');
          final y = _d(args, 'y');
          final w = _d(args, 'width');
          final h = _d(args, 'height');
          doc.add(CadPolyline([
            Offset(x, y),
            Offset(x + w, y),
            Offset(x + w, y + h),
            Offset(x, y + h),
          ], closed: true, layer: _layer(args)));
          onChange();
          return const ToolResult(ok: true, output: 'Rectangle added.');

        case 'draw_polyline':
          final pts = _parsePoints(args['points'] as String? ?? '');
          if (pts.length < 2) {
            return const ToolResult(ok: false, error: 'Need at least 2 points.');
          }
          doc.add(CadPolyline(pts,
              closed: args['closed'] == true, layer: _layer(args)));
          onChange();
          return ToolResult(ok: true, output: 'Polyline (${pts.length} pts) added.');

        case 'draw_wall':
          _wall(args);
          onChange();
          return const ToolResult(ok: true, output: 'Wall added (single, with openings).');

        case 'draw_window':
          _window(args);
          onChange();
          return const ToolResult(ok: true, output: 'Window added.');

        case 'place_door':
          return _placeOpening(args, isDoor: true);

        case 'place_window':
          return _placeOpening(args, isDoor: false);

        case 'draw_room':
          _room(args);
          onChange();
          return const ToolResult(
              ok: true, output: 'Room envelope (4 shared walls) added.');

        case 'draw_column':
          _column(args);
          onChange();
          return const ToolResult(ok: true, output: 'Column added.');

        case 'draw_door':
          _door(args);
          onChange();
          return const ToolResult(ok: true, output: 'Door added.');

        case 'add_room_tag':
          _roomTag(args);
          onChange();
          return const ToolResult(ok: true, output: 'Room tag added.');

        case 'add_axis':
          _axis(args);
          onChange();
          return const ToolResult(ok: true, output: 'Grid axis added.');

        case 'draw_hatch':
          _hatch(args);
          onChange();
          return const ToolResult(ok: true, output: 'Hatch added.');

        case 'add_level':
          _level(args);
          onChange();
          return const ToolResult(ok: true, output: 'Level marker added.');

        case 'add_title_block':
          _titleBlock(args);
          onChange();
          return const ToolResult(
              ok: true, output: 'Border + title block added.');

        case 'add_text':
          doc.add(CadText(_d(args, 'x'), _d(args, 'y'),
              (args['text'] as String?) ?? '',
              height: _d(args, 'height', 200),
              rotation: _d(args, 'rotation', 0),
              layer: _layer(args)));
          onChange();
          return const ToolResult(ok: true, output: 'Text added.');

        case 'add_dimension':
          doc.add(CadDimension(_d(args, 'x1'), _d(args, 'y1'), _d(args, 'x2'),
              _d(args, 'y2'),
              offset: _d(args, 'offset', 300), layer: _layer(args)));
          onChange();
          return const ToolResult(ok: true, output: 'Dimension added.');

        case 'get_drawing_info':
          return ToolResult(ok: true, output: doc.summary());

        case 'clear_drawing':
          doc.clear();
          onChange();
          return const ToolResult(ok: true, output: 'Drawing cleared.');

        case 'new_sheet':
          final n = (args['name'] as String?)?.trim();
          if (n == null || n.isEmpty) {
            return const ToolResult(ok: false, error: 'Sheet name required.');
          }
          project.newSheet(n);
          onChange();
          return ToolResult(
              ok: true,
              output: 'New sheet "$n" created and active. Draw it from here.');

        case 'set_sheet':
          final n = (args['name'] as String?)?.trim() ?? '';
          final ok = project.setSheet(n);
          onChange();
          return ToolResult(
              ok: ok,
              output: ok ? 'Switched to sheet "$n".' : 'No sheet named "$n".',
              error: ok ? null : 'No sheet named "$n".');

        case 'web_search':
          return await _webSearch((args['query'] as String?) ?? '');

        case 'export_dxf':
          return await _exportDxf(config, args['filename'] as String?);

        case 'push_to_autocad':
          return await _push(config);

        default:
          return ToolResult(ok: false, error: 'Unknown tool: $name');
      }
    } catch (e) {
      return ToolResult(ok: false, error: e.toString());
    }
  }

  List<Offset> _parsePoints(String raw) {
    final out = <Offset>[];
    for (final tok in raw.split(RegExp(r'\s+'))) {
      final t = tok.trim();
      if (t.isEmpty) continue;
      final parts = t.split(',');
      if (parts.length < 2) continue;
      final x = double.tryParse(parts[0]);
      final y = double.tryParse(parts[1]);
      if (x != null && y != null) out.add(Offset(x, y));
    }
    return out;
  }

  List<List<double>> _parseOpenings(Object? raw) {
    if (raw is! String || raw.trim().isEmpty) return const [];
    final out = <List<double>>[];
    for (final tok in raw.split(RegExp(r'\s+'))) {
      final parts = tok.split(':');
      if (parts.length < 2) continue;
      final s = double.tryParse(parts[0]);
      final w = double.tryParse(parts[1]);
      if (s != null && w != null && w > 0) out.add([s, w]);
    }
    return out;
  }

  void _wall(Map<String, Object?> args) {
    final t = _d(args, 'thickness', 200);
    doc.add(CadWall(
      _d(args, 'x1'),
      _d(args, 'y1'),
      _d(args, 'x2'),
      _d(args, 'y2'),
      thickness: t <= 0 ? 200 : t,
      openings: _parseOpenings(args['openings']),
      layer: _layer(args),
    ));
  }

  void _window(Map<String, Object?> args) {
    final x1 = _d(args, 'x1');
    final y1 = _d(args, 'y1');
    final x2 = _d(args, 'x2');
    final y2 = _d(args, 'y2');
    final t = _d(args, 'thickness', 200);
    final layer = _layer(args);
    final dx = x2 - x1;
    final dy = y2 - y1;
    final len = math.sqrt(dx * dx + dy * dy);
    if (len == 0) return;
    final nx = -dy / len;
    final ny = dx / len;
    for (final s in [t / 6, -t / 6]) {
      doc.add(CadLine(x1 + nx * s, y1 + ny * s, x2 + nx * s, y2 + ny * s,
          layer: layer));
    }
    doc.add(CadLine(x1 + nx * t / 2, y1 + ny * t / 2, x1 - nx * t / 2,
        y1 - ny * t / 2,
        layer: layer));
    doc.add(CadLine(x2 + nx * t / 2, y2 + ny * t / 2, x2 - nx * t / 2,
        y2 - ny * t / 2,
        layer: layer));
  }

  void _room(Map<String, Object?> args) {
    final x = _d(args, 'x');
    final y = _d(args, 'y');
    final w = _d(args, 'width');
    final h = _d(args, 'height');
    final t = _d(args, 'wall_thickness', 200);
    final layer = _layer(args);
    final th = t <= 0 ? 200.0 : t;
    doc.add(CadWall(x, y, x + w, y, thickness: th, layer: layer));
    doc.add(CadWall(x + w, y, x + w, y + h, thickness: th, layer: layer));
    doc.add(CadWall(x + w, y + h, x, y + h, thickness: th, layer: layer));
    doc.add(CadWall(x, y + h, x, y, thickness: th, layer: layer));
  }

  List<Offset>? _clipToRect(Offset p1, Offset p2, double l, double t, double r,
      double b) {
    double t0 = 0, t1 = 1;
    final dx = p2.dx - p1.dx;
    final dy = p2.dy - p1.dy;
    final p = [-dx, dx, -dy, dy];
    final q = [p1.dx - l, r - p1.dx, p1.dy - t, b - p1.dy];
    for (var i = 0; i < 4; i++) {
      if (p[i] == 0) {
        if (q[i] < 0) return null;
      } else {
        final u = q[i] / p[i];
        if (p[i] < 0) {
          if (u > t1) return null;
          if (u > t0) t0 = u;
        } else {
          if (u < t0) return null;
          if (u < t1) t1 = u;
        }
      }
    }
    return [
      Offset(p1.dx + t0 * dx, p1.dy + t0 * dy),
      Offset(p1.dx + t1 * dx, p1.dy + t1 * dy),
    ];
  }

  void _hatch(Map<String, Object?> args) {
    final x = _d(args, 'x');
    final y = _d(args, 'y');
    final w = _d(args, 'width');
    final h = _d(args, 'height');
    if (w <= 0 || h <= 0) return;
    final spacing = _d(args, 'spacing', 250).clamp(40.0, 100000.0);
    final angle = _d(args, 'angle', 45) * math.pi / 180;
    final layer = _layer(args);
    final l = x, r = x + w, t = y, b = y + h;
    final ux = math.cos(angle), uy = math.sin(angle);
    final nx = -uy, ny = ux;
    double minC = 1e18, maxC = -1e18;
    for (final c in [
      [l, t],
      [r, t],
      [r, b],
      [l, b]
    ]) {
      final d = c[0] * nx + c[1] * ny;
      minC = math.min(minC, d);
      maxC = math.max(maxC, d);
    }
    final big = (w + h) * 2;
    for (var c = (minC / spacing).ceil() * spacing; c <= maxC; c += spacing) {
      final p0x = nx * c, p0y = ny * c;
      final seg = _clipToRect(Offset(p0x - ux * big, p0y - uy * big),
          Offset(p0x + ux * big, p0y + uy * big), l, t, r, b);
      if (seg != null) {
        doc.add(CadLine(seg[0].dx, seg[0].dy, seg[1].dx, seg[1].dy,
            layer: layer));
      }
    }
  }

  void _level(Map<String, Object?> args) {
    final x = _d(args, 'x');
    final y = _d(args, 'y');
    final value = (args['value'] as String?)?.trim() ?? '0.000';
    final s = _d(args, 'size', 250);
    final layer = _layer(args);
    doc.add(CadPolyline([
      Offset(x, y),
      Offset(x - s * 0.6, y + s),
      Offset(x + s * 0.6, y + s),
    ], closed: true, filled: true, layer: layer));
    doc.add(CadLine(x - s * 0.6, y + s, x + s * 4, y + s, layer: layer));
    final label = value.startsWith('+') || value.startsWith('-') ? value : '+$value';
    doc.add(CadText(x + s * 0.6, y + s * 1.2, label, height: s * 0.9, layer: layer));
  }

  void _axis(Map<String, Object?> args) {
    final x1 = _d(args, 'x1');
    final y1 = _d(args, 'y1');
    final x2 = _d(args, 'x2');
    final y2 = _d(args, 'y2');
    final label = (args['label'] as String?)?.trim() ?? '';
    doc.layers.putIfAbsent('AXES', () => const CadLayer('AXES', 1));
    const layer = 'AXES';
    doc.add(CadLine(x1, y1, x2, y2, layer: layer));
    final dx = x1 - x2;
    final dy = y1 - y2;
    final len = math.sqrt(dx * dx + dy * dy);
    if (len == 0) return;
    final r = _d(args, 'bubble', 350);
    final ux = dx / len;
    final uy = dy / len;
    final cx = x1 + ux * (r + 30);
    final cy = y1 + uy * (r + 30);
    doc.add(CadCircle(cx, cy, r, layer: layer));
    if (label.isNotEmpty) {
      doc.add(CadText(cx - r * 0.45, cy - r * 0.55, label,
          height: r * 1.0, layer: layer));
    }
  }

  void _titleBlock(Map<String, Object?> args) {
    final ext = doc.extents();
    doc.layers.putIfAbsent('FRAME', () => const CadLayer('FRAME', 7));
    const layer = 'FRAME';

    final minX = ext.left;
    final maxX = ext.right;
    final minY = ext.top;
    final maxY = ext.bottom;
    final size = math.max(maxX - minX, maxY - minY);

    final tbW = math.max(size * 0.32, 4000);
    final tbH = math.max(size * 0.11, 1600);
    final m = math.max(size * 0.05 + 400, tbH + 400);

    final bx1 = minX - m;
    final bx2 = maxX + m;
    final byLow = minY - m;
    final byHigh = maxY + m;

    doc.add(CadPolyline([
      Offset(bx1, byLow),
      Offset(bx2, byLow),
      Offset(bx2, byHigh),
      Offset(bx1, byHigh),
    ], closed: true, layer: layer));

    final sx2 = bx2 - size * 0.02;
    final sx1 = sx2 - tbW;
    final syLow = byLow + size * 0.02;
    final syHigh = syLow + tbH;
    doc.add(CadPolyline([
      Offset(sx1, syLow),
      Offset(sx2, syLow),
      Offset(sx2, syHigh),
      Offset(sx1, syHigh),
    ], closed: true, layer: layer));
    for (var i = 1; i < 4; i++) {
      final y = syLow + tbH * i / 4;
      doc.add(CadLine(sx1, y, sx2, y, layer: layer));
    }

    final h = tbH * 0.14;
    final title = (args['title'] as String?)?.trim() ?? 'Plan';
    final project = (args['project'] as String?)?.trim() ?? '';
    final sheet = (args['sheet'] as String?)?.trim() ?? '';
    final scale = (args['scale'] as String?)?.trim() ?? '1:100';
    final px = sx1 + tbW * 0.04;
    doc.add(CadText(px, syLow + tbH * 0.80, title, height: h * 1.3, layer: layer));
    if (project.isNotEmpty) {
      doc.add(CadText(px, syLow + tbH * 0.55, project, height: h, layer: layer));
    }
    doc.add(CadText(px, syLow + tbH * 0.30, 'M $scale', height: h, layer: layer));
    doc.add(CadText(px, syLow + tbH * 0.05,
        'ArzuCAD${sheet.isEmpty ? '' : '   Varaq $sheet'}',
        height: h * 0.85, layer: layer));
  }

  void _roomTag(Map<String, Object?> args) {
    final x = _d(args, 'x');
    final y = _d(args, 'y');
    final r = _d(args, 'radius', 350);
    final n = _i(args, 'number', 0);
    final layer = _layer(args);
    doc.add(CadCircle(x, y, r, layer: layer));
    final h = r * 1.1;
    doc.add(CadText(x - h * 0.3, y - h / 2, '$n',
        height: h, rotation: 0, layer: layer));
  }

  void _column(Map<String, Object?> args) {
    final x = _d(args, 'x');
    final y = _d(args, 'y');
    final s = _d(args, 'size', 400);
    final shape = (args['shape'] as String?)?.toLowerCase() ?? 'square';
    final layer = _layer(args);
    if (shape.startsWith('r')) {
      doc.add(CadCircle(x, y, s / 2, filled: true, layer: layer));
    } else {
      final hh = s / 2;
      doc.add(CadPolyline([
        Offset(x - hh, y - hh),
        Offset(x + hh, y - hh),
        Offset(x + hh, y + hh),
        Offset(x - hh, y + hh),
      ], closed: true, filled: true, layer: layer));
    }
  }

  ToolResult _placeOpening(Map<String, Object?> args, {required bool isDoor}) {
    final x = _d(args, 'x');
    final y = _d(args, 'y');
    final w = _d(args, 'width', isDoor ? 900 : 1200);
    final swing = (args['swing'] as String?)?.toLowerCase() ?? 'left';

    int bestIdx = -1;
    double bestPos = 0, bestDist = 1e18, bestLen = 0, bestThk = 200;
    double bx1 = 0, by1 = 0, bux = 1, buy = 0;
    for (var i = 0; i < doc.entities.length; i++) {
      final e = doc.entities[i];
      if (e is! CadWall) continue;
      final dx = e.x2 - e.x1;
      final dy = e.y2 - e.y1;
      final len2 = dx * dx + dy * dy;
      if (len2 == 0) continue;
      var t = ((x - e.x1) * dx + (y - e.y1) * dy) / len2;
      t = t.clamp(0.0, 1.0);
      final px = e.x1 + t * dx;
      final py = e.y1 + t * dy;
      final dist = math.sqrt((x - px) * (x - px) + (y - py) * (y - py));
      final len = math.sqrt(len2);
      if (dist <= e.thickness * 1.5 && dist < bestDist) {
        bestDist = dist;
        bestIdx = i;
        bestLen = len;
        bestThk = e.thickness;
        bestPos = t * len;
        bx1 = e.x1;
        by1 = e.y1;
        bux = dx / len;
        buy = dy / len;
      }
    }

    if (bestIdx < 0) {
      if (isDoor) {
        _door(args);
      } else {
        _window(args);
      }
      onChange();
      return ToolResult(
          ok: true,
          output: isDoor
              ? 'Door drawn (no wall found at point — placed as-is).'
              : 'Window drawn (no wall found at point).');
    }

    final wall = doc.entities[bestIdx] as CadWall;
    final double s =
        (bestPos - w / 2).clamp(0.0, math.max(0.0, bestLen - w)).toDouble();
    doc.entities[bestIdx] = CadWall(wall.x1, wall.y1, wall.x2, wall.y2,
        thickness: wall.thickness,
        openings: [
          ...wall.openings,
          [s, w]
        ],
        layer: wall.layer);

    final ox = bx1 + bux * s;
    final oy = by1 + buy * s;
    final ex = bx1 + bux * (s + w);
    final ey = by1 + buy * (s + w);
    final nx = -buy;
    final ny = bux;
    final sign = swing.startsWith('r') ? -1.0 : 1.0;

    if (isDoor) {
      doc.layers.putIfAbsent('DOORS', () => const CadLayer('DOORS', 3));
      const layer = 'DOORS';
      final lx = ox + nx * w * sign;
      final ly = oy + ny * w * sign;
      doc.add(CadLine(ox, oy, lx, ly, layer: layer));
      final a0 = math.atan2(buy, bux) * 180 / math.pi;
      final a1 = math.atan2(ny * sign, nx * sign) * 180 / math.pi;
      doc.add(CadArc(ox, oy, w, sign > 0 ? a0 : a1, sign > 0 ? a1 : a0,
          layer: layer));
    } else {
      doc.layers.putIfAbsent('WINDOWS', () => const CadLayer('WINDOWS', 4));
      const layer = 'WINDOWS';
      final t = bestThk;
      for (final off in [t / 6, -t / 6]) {
        doc.add(CadLine(ox + nx * off, oy + ny * off, ex + nx * off,
            ey + ny * off,
            layer: layer));
      }
    }
    onChange();
    return ToolResult(
        ok: true, output: '${isDoor ? 'Door' : 'Window'} placed in wall.');
  }

  void _door(Map<String, Object?> args) {
    final x = _d(args, 'x');
    final y = _d(args, 'y');
    final w = _d(args, 'width', 900);
    final a = _d(args, 'angle', 0) * math.pi / 180;
    final layer = _layer(args);
    final open = a + math.pi / 2;
    final ex = x + w * math.cos(open);
    final ey = y + w * math.sin(open);
    doc.add(CadLine(x, y, ex, ey, layer: layer));
    doc.add(CadArc(x, y, w, _deg(a), _deg(open), layer: layer));
  }

  double _deg(double rad) {
    var d = rad * 180 / math.pi;
    while (d < 0) {
      d += 360;
    }
    return d % 360;
  }

  Future<ToolResult> _webSearch(String query) async {
    if (query.trim().isEmpty) {
      return const ToolResult(ok: false, error: 'Empty query.');
    }
    try {
      final uri = Uri.parse('https://s.jina.ai/${Uri.encodeComponent(query)}');
      final res = await http
          .get(uri, headers: {'Accept': 'text/plain'}).timeout(
              const Duration(seconds: 25));
      if (res.statusCode != 200) {
        return ToolResult(ok: false, error: 'Search HTTP ${res.statusCode}');
      }
      var body = utf8.decode(res.bodyBytes);
      if (body.length > 4000) body = '${body.substring(0, 4000)}\n…';
      return ToolResult(ok: true, output: body);
    } catch (e) {
      return ToolResult(ok: false, error: 'Search failed: $e');
    }
  }

  Future<ToolResult> _exportDxf(AppConfig config, String? filename) async {
    try {
      final paths = await AutocadBridge.sync(doc, config.outputDir);
      var target = paths.dxf;
      if (filename != null && filename.trim().isNotEmpty) {
        final clean = filename.trim().replaceAll(RegExp(r'\.dxf$'), '');
        final renamed = p.join(paths.dir, '$clean.dxf');
        File(paths.dxf).copySync(renamed);
        target = renamed;
      }
      return ToolResult(
          ok: true,
          output: 'DXF saqlandi: $target\nAutoCAD‘da OPEN orqali oching.');
    } catch (e) {
      return ToolResult(ok: false, error: 'DXF export failed: $e');
    }
  }

  Future<ToolResult> _push(AppConfig config) async {
    try {
      final paths = await AutocadBridge.sync(doc, config.outputDir);
      return ToolResult(
        ok: true,
        output: 'Tayyor.\nDXF: ${paths.dxf}\nScript: ${paths.script}\n'
            'AutoCAD‘da bir marta: (load "${paths.lisp.replaceAll('\\', '/')}")\n'
            'Keyin har safar: ARZU buyrug‘ini yozing — chizma chiziladi.',
      );
    } catch (e) {
      return ToolResult(ok: false, error: 'Push failed: $e');
    }
  }
}
