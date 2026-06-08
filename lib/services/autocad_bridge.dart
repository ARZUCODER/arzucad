import 'dart:io';
import 'dart:math' as math;

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../models/cad_document.dart';
import '../models/cad_entity.dart';
import 'dxf_exporter.dart';

class BridgePaths {
  final String dxf;
  final String script;
  final String lisp;
  final String dir;
  const BridgePaths(this.dir, this.dxf, this.script, this.lisp);
}

class AutocadBridge {
  static Future<String> resolveDir(String configured) async {
    if (configured.trim().isNotEmpty) {
      final d = Directory(configured.trim());
      if (!d.existsSync()) d.createSync(recursive: true);
      return d.path;
    }
    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(docs.path, 'ArzuCAD'));
    if (!dir.existsSync()) dir.createSync(recursive: true);
    return dir.path;
  }

  static Future<BridgePaths> sync(CadDocument doc, String configuredDir) async {
    final dir = await resolveDir(configuredDir);
    final dxfPath = p.join(dir, 'arzucad.dxf');
    final scrPath = p.join(dir, 'arzucad.scr');
    final lspPath = p.join(dir, 'arzucad.lsp');

    File(dxfPath).writeAsStringSync(DxfExporter.export(doc));
    File(scrPath).writeAsStringSync(_script(doc));
    File(lspPath).writeAsStringSync(_lisp(scrPath));

    return BridgePaths(dir, dxfPath, scrPath, lspPath);
  }

  static String _pt(double x, double y) =>
      '${_n(x)},${_n(y)}';

  static String _n(double v) {
    final s = v.toStringAsFixed(4);
    return s.contains('.') ? s.replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '') : s;
  }

  static String _script(CadDocument doc) {
    final b = StringBuffer();
    final used = <String>{};
    for (final layer in doc.layers.values) {
      if (layer.name == '0') continue;
      b.writeln('_.-LAYER _M ${layer.name} _C ${layer.color} ${layer.name} ');
    }
    for (final e in doc.entities) {
      if (!used.contains(e.layer)) used.add(e.layer);
      b.writeln('_.CLAYER ${e.layer}');
      _scrEntity(b, e);
    }
    b.writeln('_.ZOOM _E');
    return b.toString();
  }

  static void _scrEntity(StringBuffer b, CadEntity e) {
    if (e is CadWall) {
      for (final q in e.quads()) {
        b.write('_.PLINE ');
        for (var i = 0; i < 8; i += 2) {
          b.write('${_pt(q[i], q[i + 1])} ');
        }
        b.writeln('_C');
      }
      return;
    }
    if (e is CadLine) {
      b.writeln('_.LINE ${_pt(e.x1, e.y1)} ${_pt(e.x2, e.y2)} ');
    } else if (e is CadCircle) {
      b.writeln('_.CIRCLE ${_pt(e.cx, e.cy)} ${_n(e.r)}');
    } else if (e is CadArc) {
      final s = e.startAngle * math.pi / 180;
      final en = e.endAngle * math.pi / 180;
      final sx = e.cx + e.r * math.cos(s);
      final sy = e.cy + e.r * math.sin(s);
      final ex = e.cx + e.r * math.cos(en);
      final ey = e.cy + e.r * math.sin(en);
      b.writeln('_.ARC _C ${_pt(e.cx, e.cy)} ${_pt(sx, sy)} ${_pt(ex, ey)}');
    } else if (e is CadPolyline) {
      b.write('_.PLINE ');
      for (final pt in e.points) {
        b.write('${_pt(pt.dx, pt.dy)} ');
      }
      b.writeln(e.closed ? '_C' : '');
    } else if (e is CadText) {
      b.writeln('_.TEXT ${_pt(e.x, e.y)} ${_n(e.height)} ${_n(e.rotation)} ${e.value}');
    } else if (e is CadDimension) {
      b.writeln('_.DIMLINEAR ${_pt(e.x1, e.y1)} ${_pt(e.x2, e.y2)} ${_pt((e.x1 + e.x2) / 2, (e.y1 + e.y2) / 2 + e.offset)}');
    }
  }

  static String _lisp(String scrPath) {
    final esc = scrPath.replaceAll('\\', '\\\\');
    final b = StringBuffer();
    b.writeln('(defun C:ARZU ( / )');
    b.writeln('  (command "_.SCRIPT" "$esc")');
    b.writeln('  (princ "\\nArzuCAD: chizma yuklandi.")');
    b.writeln('  (princ)');
    b.writeln(')');
    b.writeln('(princ "\\nArzuCAD tayyor. ARZU buyrug\'ini yozing.")');
    b.writeln('(princ)');
    return b.toString();
  }
}
