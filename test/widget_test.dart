import 'package:flutter_test/flutter_test.dart';

import 'package:arzucad/models/cad_document.dart';
import 'package:arzucad/models/cad_entity.dart';
import 'package:arzucad/services/dxf_exporter.dart';

void main() {
  test('DXF export contains entities', () {
    final doc = CadDocument();
    doc.add(const CadLine(0, 0, 1000, 0));
    doc.add(const CadCircle(500, 500, 250));
    final dxf = DxfExporter.export(doc);
    expect(dxf.contains('LINE'), true);
    expect(dxf.contains('CIRCLE'), true);
    expect(dxf.contains('EOF'), true);
  });
}
