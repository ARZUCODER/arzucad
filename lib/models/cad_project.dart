import 'cad_document.dart';

class CadSheet {
  String name;
  final CadDocument document;
  CadSheet(this.name) : document = CadDocument();

  Map<String, dynamic> toJson() => {
        'name': name,
        'drawing': document.toJson(),
      };

  factory CadSheet.fromJson(Map<String, dynamic> j) {
    final s = CadSheet(j['name'] as String? ?? 'Varaq');
    final d = j['drawing'];
    if (d is Map) s.document.loadJson(Map<String, dynamic>.from(d));
    return s;
  }
}

class CadProject {
  final List<CadSheet> sheets = [CadSheet('Plan')];
  int active = 0;

  CadSheet get currentSheet => sheets[active.clamp(0, sheets.length - 1)];
  CadDocument get current => currentSheet.document;

  CadSheet newSheet(String name) {
    final existing = _indexOf(name);
    if (existing >= 0) {
      active = existing;
      return sheets[existing];
    }
    final s = CadSheet(name);
    sheets.add(s);
    active = sheets.length - 1;
    return s;
  }

  bool setSheet(String name) {
    final i = _indexOf(name);
    if (i < 0) return false;
    active = i;
    return true;
  }

  int _indexOf(String name) =>
      sheets.indexWhere((s) => s.name.toLowerCase() == name.trim().toLowerCase());

  void removeSheet(int index) {
    if (sheets.length <= 1) {
      sheets[0].document.clear();
      sheets[0].name = 'Plan';
      active = 0;
      return;
    }
    sheets.removeAt(index);
    if (active >= sheets.length) active = sheets.length - 1;
  }

  void reset() {
    sheets
      ..clear()
      ..add(CadSheet('Plan'));
    active = 0;
  }

  Map<String, dynamic> toJson() => {
        'active': active,
        'sheets': sheets.map((s) => s.toJson()).toList(),
      };

  void loadJson(Map<String, dynamic> j) {
    if (j['sheets'] is! List) {
      reset();
      current.loadJson(j);
      return;
    }
    final list = (j['sheets'] as List?) ?? const [];
    sheets.clear();
    for (final s in list) {
      sheets.add(CadSheet.fromJson(Map<String, dynamic>.from(s as Map)));
    }
    if (sheets.isEmpty) sheets.add(CadSheet('Plan'));
    active = ((j['active'] as num?)?.toInt() ?? 0).clamp(0, sheets.length - 1);
  }
}
