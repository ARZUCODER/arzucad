import 'dart:ui';

import 'cad_entity.dart';

class CadDocument {
  final List<CadEntity> entities = [];
  final Map<String, CadLayer> layers = {'0': const CadLayer('0', 7)};
  String currentLayer = '0';

  void add(CadEntity e) => entities.add(e);

  void clear() {
    entities.clear();
    layers
      ..clear()
      ..['0'] = const CadLayer('0', 7);
    currentLayer = '0';
  }

  void setLayer(String name, int color) {
    layers[name] = CadLayer(name, color);
    currentLayer = name;
  }

  Rect extents() {
    if (entities.isEmpty) return const Rect.fromLTWH(0, 0, 100, 100);
    Rect r = entities.first.bounds;
    for (final e in entities.skip(1)) {
      r = r.expandToInclude(e.bounds);
    }
    if (r.width == 0 && r.height == 0) {
      r = Rect.fromCenter(center: r.center, width: 100, height: 100);
    }
    return r;
  }

  Map<String, dynamic> toJson() => {
        'currentLayer': currentLayer,
        'layers': layers.map((k, v) => MapEntry(k, v.color)),
        'entities': entities.map((e) => e.toJson()).toList(),
      };

  void loadJson(Map<String, dynamic> j) {
    clear();
    final ls = (j['layers'] as Map?) ?? const {};
    ls.forEach((k, v) {
      layers[k as String] = CadLayer(k, (v as num).toInt());
    });
    currentLayer = j['currentLayer'] as String? ?? '0';
    for (final e in (j['entities'] as List? ?? const [])) {
      final ent = cadEntityFromJson(Map<String, dynamic>.from(e as Map));
      if (ent != null) entities.add(ent);
    }
  }

  String summary() {
    if (entities.isEmpty) return 'Drawing is empty.';
    final counts = <String, int>{};
    for (final e in entities) {
      counts[e.kind] = (counts[e.kind] ?? 0) + 1;
    }
    final ext = extents();
    final parts = counts.entries.map((e) => '${e.value} ${e.key}').join(', ');
    return 'Entities: $parts. Layers: ${layers.keys.join(', ')}. '
        'Extents: ${ext.left.toStringAsFixed(0)},${ext.top.toStringAsFixed(0)} '
        'to ${ext.right.toStringAsFixed(0)},${ext.bottom.toStringAsFixed(0)}.';
  }
}
