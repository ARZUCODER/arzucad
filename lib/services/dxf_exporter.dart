import 'dart:math' as math;

import '../models/cad_document.dart';
import '../models/cad_entity.dart';

class DxfExporter {
  static String export(CadDocument doc) {
    final b = StringBuffer();
    void g(int code, Object value) {
      b.writeln(code);
      b.writeln(value);
    }

    g(0, 'SECTION');
    g(2, 'HEADER');
    g(9, r'$ACADVER');
    g(1, 'AC1015');
    g(9, r'$INSUNITS');
    g(70, 4);
    g(0, 'ENDSEC');

    g(0, 'SECTION');
    g(2, 'TABLES');
    g(0, 'TABLE');
    g(2, 'LAYER');
    g(70, doc.layers.length);
    for (final layer in doc.layers.values) {
      g(0, 'LAYER');
      g(2, layer.name);
      g(70, 0);
      g(62, layer.color);
      g(6, 'CONTINUOUS');
    }
    g(0, 'ENDTAB');
    g(0, 'ENDSEC');

    g(0, 'SECTION');
    g(2, 'ENTITIES');
    for (final e in doc.entities) {
      _entity(g, e);
    }
    g(0, 'ENDSEC');
    g(0, 'EOF');
    return b.toString();
  }

  static void _entity(void Function(int, Object) g, CadEntity e) {
    if (e is CadWall) {
      for (final q in e.quads()) {
        g(0, 'LWPOLYLINE');
        g(8, e.layer);
        g(90, 4);
        g(70, 1);
        for (var i = 0; i < 8; i += 2) {
          g(10, q[i]);
          g(20, q[i + 1]);
        }
      }
      return;
    }
    if (e is CadLine) {
      g(0, 'LINE');
      g(8, e.layer);
      g(10, e.x1);
      g(20, e.y1);
      g(30, 0);
      g(11, e.x2);
      g(21, e.y2);
      g(31, 0);
    } else if (e is CadCircle) {
      g(0, 'CIRCLE');
      g(8, e.layer);
      g(10, e.cx);
      g(20, e.cy);
      g(30, 0);
      g(40, e.r);
    } else if (e is CadArc) {
      g(0, 'ARC');
      g(8, e.layer);
      g(10, e.cx);
      g(20, e.cy);
      g(30, 0);
      g(40, e.r);
      g(50, e.startAngle);
      g(51, e.endAngle);
    } else if (e is CadPolyline) {
      g(0, 'LWPOLYLINE');
      g(8, e.layer);
      g(90, e.points.length);
      g(70, e.closed ? 1 : 0);
      for (final p in e.points) {
        g(10, p.dx);
        g(20, p.dy);
      }
    } else if (e is CadText) {
      g(0, 'TEXT');
      g(8, e.layer);
      g(10, e.x);
      g(20, e.y);
      g(30, 0);
      g(40, e.height);
      g(1, e.value);
      g(50, e.rotation);
    } else if (e is CadDimension) {
      _dimension(g, e);
    }
  }

  static void _dimension(void Function(int, Object) g, CadDimension d) {
    final dx = d.x2 - d.x1;
    final dy = d.y2 - d.y1;
    final len = math.sqrt(dx * dx + dy * dy);
    if (len == 0) return;
    final nx = -dy / len;
    final ny = dx / len;
    final ox1 = d.x1 + nx * d.offset;
    final oy1 = d.y1 + ny * d.offset;
    final ox2 = d.x2 + nx * d.offset;
    final oy2 = d.y2 + ny * d.offset;

    void line(double x1, double y1, double x2, double y2) {
      g(0, 'LINE');
      g(8, d.layer);
      g(10, x1);
      g(20, y1);
      g(30, 0);
      g(11, x2);
      g(21, y2);
      g(31, 0);
    }

    line(d.x1, d.y1, ox1, oy1);
    line(d.x2, d.y2, ox2, oy2);
    line(ox1, oy1, ox2, oy2);

    final mx = (ox1 + ox2) / 2;
    final my = (oy1 + oy2) / 2;
    g(0, 'TEXT');
    g(8, d.layer);
    g(10, mx);
    g(20, my + 1);
    g(30, 0);
    g(40, math.max(2.5, len * 0.04));
    g(1, len.toStringAsFixed(0));
    g(50, 0);
  }
}
