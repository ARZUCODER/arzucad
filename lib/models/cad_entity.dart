import 'dart:math' as math;
import 'dart:ui';

class CadLayer {
  final String name;
  final int color;
  const CadLayer(this.name, this.color);
}

abstract class CadEntity {
  final String layer;
  const CadEntity({this.layer = '0'});

  Rect get bounds;
  String get kind;
  Map<String, Object?> describe();
  Map<String, dynamic> toJson();
}

CadEntity? cadEntityFromJson(Map<String, dynamic> j) {
  double d(String k) => (j[k] as num?)?.toDouble() ?? 0;
  final layer = j['layer'] as String? ?? '0';
  switch (j['t']) {
    case 'line':
      return CadLine(d('x1'), d('y1'), d('x2'), d('y2'), layer: layer);
    case 'circle':
      return CadCircle(d('cx'), d('cy'), d('r'),
          filled: j['fill'] == true, layer: layer);
    case 'arc':
      return CadArc(d('cx'), d('cy'), d('r'), d('sa'), d('ea'), layer: layer);
    case 'poly':
      final pts = (j['pts'] as List?)
              ?.map((p) => Offset(
                  (p[0] as num).toDouble(), (p[1] as num).toDouble()))
              .toList() ??
          <Offset>[];
      return CadPolyline(pts,
          closed: j['closed'] == true, filled: j['fill'] == true, layer: layer);
    case 'text':
      return CadText(d('x'), d('y'), j['v'] as String? ?? '',
          height: d('h'), rotation: d('rot'), layer: layer);
    case 'dim':
      return CadDimension(d('x1'), d('y1'), d('x2'), d('y2'),
          offset: d('off'), layer: layer);
    case 'wall':
      final ops = (j['op'] as List?)
              ?.map((o) => (o as List).map((v) => (v as num).toDouble()).toList())
              .toList() ??
          const <List<double>>[];
      return CadWall(d('x1'), d('y1'), d('x2'), d('y2'),
          thickness: d('th') == 0 ? 200 : d('th'), openings: ops, layer: layer);
  }
  return null;
}

class CadLine extends CadEntity {
  final double x1, y1, x2, y2;
  const CadLine(this.x1, this.y1, this.x2, this.y2, {super.layer});

  @override
  String get kind => 'line';

  @override
  Rect get bounds => Rect.fromLTRB(
        math.min(x1, x2),
        math.min(y1, y2),
        math.max(x1, x2),
        math.max(y1, y2),
      );

  @override
  Map<String, Object?> describe() =>
      {'kind': kind, 'from': '$x1,$y1', 'to': '$x2,$y2', 'layer': layer};

  @override
  Map<String, dynamic> toJson() =>
      {'t': 'line', 'x1': x1, 'y1': y1, 'x2': x2, 'y2': y2, 'layer': layer};
}

class CadCircle extends CadEntity {
  final double cx, cy, r;
  final bool filled;
  const CadCircle(this.cx, this.cy, this.r, {this.filled = false, super.layer});

  @override
  String get kind => 'circle';

  @override
  Rect get bounds => Rect.fromLTRB(cx - r, cy - r, cx + r, cy + r);

  @override
  Map<String, Object?> describe() =>
      {'kind': kind, 'center': '$cx,$cy', 'radius': r, 'layer': layer};

  @override
  Map<String, dynamic> toJson() => {
        't': 'circle',
        'cx': cx,
        'cy': cy,
        'r': r,
        if (filled) 'fill': true,
        'layer': layer,
      };
}

class CadArc extends CadEntity {
  final double cx, cy, r, startAngle, endAngle;
  const CadArc(this.cx, this.cy, this.r, this.startAngle, this.endAngle,
      {super.layer});

  @override
  String get kind => 'arc';

  @override
  Rect get bounds => Rect.fromLTRB(cx - r, cy - r, cx + r, cy + r);

  @override
  Map<String, Object?> describe() => {
        'kind': kind,
        'center': '$cx,$cy',
        'radius': r,
        'startAngle': startAngle,
        'endAngle': endAngle,
        'layer': layer,
      };

  @override
  Map<String, dynamic> toJson() => {
        't': 'arc',
        'cx': cx,
        'cy': cy,
        'r': r,
        'sa': startAngle,
        'ea': endAngle,
        'layer': layer,
      };
}

class CadPolyline extends CadEntity {
  final List<Offset> points;
  final bool closed;
  final bool filled;
  const CadPolyline(this.points,
      {this.closed = false, this.filled = false, super.layer});

  @override
  String get kind => 'polyline';

  @override
  Rect get bounds {
    if (points.isEmpty) return Rect.zero;
    double minX = points.first.dx, minY = points.first.dy;
    double maxX = minX, maxY = minY;
    for (final p in points) {
      minX = math.min(minX, p.dx);
      minY = math.min(minY, p.dy);
      maxX = math.max(maxX, p.dx);
      maxY = math.max(maxY, p.dy);
    }
    return Rect.fromLTRB(minX, minY, maxX, maxY);
  }

  @override
  Map<String, Object?> describe() => {
        'kind': kind,
        'vertices': points.length,
        'closed': closed,
        'layer': layer,
      };

  @override
  Map<String, dynamic> toJson() => {
        't': 'poly',
        'pts': points.map((p) => [p.dx, p.dy]).toList(),
        'closed': closed,
        if (filled) 'fill': true,
        'layer': layer,
      };
}

class CadWall extends CadEntity {
  final double x1, y1, x2, y2, thickness;
  final List<List<double>> openings;
  const CadWall(this.x1, this.y1, this.x2, this.y2,
      {this.thickness = 200, this.openings = const [], super.layer});

  double get _len {
    final dx = x2 - x1;
    final dy = y2 - y1;
    return math.sqrt(dx * dx + dy * dy);
  }

  List<List<double>> quads() {
    final len = _len;
    if (len == 0) return const [];
    final ux = (x2 - x1) / len;
    final uy = (y2 - y1) / len;
    final h = thickness / 2;
    final nx = -uy * h;
    final ny = ux * h;
    final ops = openings
        .where((o) => o.length >= 2 && o[1] > 0)
        .map((o) => [o[0].clamp(0.0, len), (o[0] + o[1]).clamp(0.0, len)])
        .toList()
      ..sort((a, b) => a[0].compareTo(b[0]));
    final spans = <List<double>>[];
    double cur = 0;
    for (final o in ops) {
      if (o[0] > cur) spans.add([cur, o[0]]);
      cur = math.max(cur, o[1]);
    }
    if (cur < len) spans.add([cur, len]);
    List<double> pt(double t, double s) =>
        [x1 + ux * t + nx * s, y1 + uy * t + ny * s];
    final quads = <List<double>>[];
    for (final sp in spans) {
      final a = pt(sp[0], 1), b = pt(sp[1], 1), c = pt(sp[1], -1), d = pt(sp[0], -1);
      quads.add([a[0], a[1], b[0], b[1], c[0], c[1], d[0], d[1]]);
    }
    return quads;
  }

  @override
  String get kind => 'wall';

  @override
  Rect get bounds {
    final h = thickness / 2;
    return Rect.fromLTRB(
      math.min(x1, x2) - h,
      math.min(y1, y2) - h,
      math.max(x1, x2) + h,
      math.max(y1, y2) + h,
    );
  }

  @override
  Map<String, Object?> describe() => {
        'kind': kind,
        'from': '$x1,$y1',
        'to': '$x2,$y2',
        'thickness': thickness,
        'openings': openings.length,
        'layer': layer,
      };

  @override
  Map<String, dynamic> toJson() => {
        't': 'wall',
        'x1': x1,
        'y1': y1,
        'x2': x2,
        'y2': y2,
        'th': thickness,
        'op': openings,
        'layer': layer,
      };
}

class CadText extends CadEntity {
  final double x, y, height, rotation;
  final String value;
  const CadText(this.x, this.y, this.value,
      {this.height = 2.5, this.rotation = 0, super.layer});

  @override
  String get kind => 'text';

  @override
  Rect get bounds => Rect.fromLTWH(x, y, value.length * height * 0.6, height);

  @override
  Map<String, Object?> describe() =>
      {'kind': kind, 'at': '$x,$y', 'value': value, 'layer': layer};

  @override
  Map<String, dynamic> toJson() => {
        't': 'text',
        'x': x,
        'y': y,
        'v': value,
        'h': height,
        'rot': rotation,
        'layer': layer,
      };
}

class CadDimension extends CadEntity {
  final double x1, y1, x2, y2, offset;
  const CadDimension(this.x1, this.y1, this.x2, this.y2,
      {this.offset = 10, super.layer});

  double get measurement {
    final dx = x2 - x1;
    final dy = y2 - y1;
    return math.sqrt(dx * dx + dy * dy);
  }

  @override
  String get kind => 'dimension';

  @override
  Rect get bounds => Rect.fromLTRB(
        math.min(x1, x2) - offset.abs(),
        math.min(y1, y2) - offset.abs(),
        math.max(x1, x2) + offset.abs(),
        math.max(y1, y2) + offset.abs(),
      );

  @override
  Map<String, Object?> describe() => {
        'kind': kind,
        'from': '$x1,$y1',
        'to': '$x2,$y2',
        'measurement': measurement.toStringAsFixed(1),
        'layer': layer,
      };

  @override
  Map<String, dynamic> toJson() => {
        't': 'dim',
        'x1': x1,
        'y1': y1,
        'x2': x2,
        'y2': y2,
        'off': offset,
        'layer': layer,
      };
}
