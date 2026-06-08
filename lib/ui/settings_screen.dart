import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/app_config.dart';
import '../providers/providers.dart';
import '../theme/app_theme.dart';

class SettingsSheet extends ConsumerStatefulWidget {
  const SettingsSheet({super.key});

  @override
  ConsumerState<SettingsSheet> createState() => _SettingsSheetState();
}

class _SettingsSheetState extends ConsumerState<SettingsSheet> {
  late AppConfig _c;
  late TextEditingController _url;
  late TextEditingController _key;
  late TextEditingController _out;
  late TextEditingController _ext;
  late TextEditingController _int;
  late TextEditingController _wet;

  @override
  void initState() {
    super.initState();
    _c = ref.read(configProvider);
    _url = TextEditingController(text: _c.arzuCloudUrl);
    _key = TextEditingController(text: _c.arzuCloudKey);
    _out = TextEditingController(text: _c.outputDir);
    _ext = TextEditingController(text: '${_c.exteriorWall}');
    _int = TextEditingController(text: '${_c.interiorWall}');
    _wet = TextEditingController(text: '${_c.wetWall}');
  }

  @override
  void dispose() {
    _url.dispose();
    _key.dispose();
    _out.dispose();
    _ext.dispose();
    _int.dispose();
    _wet.dispose();
    super.dispose();
  }

  int _parse(TextEditingController c, int fallback) =>
      int.tryParse(c.text.trim()) ?? fallback;

  void _apply() {
    final updated = _c.copyWith(
      arzuCloudUrl: _url.text.trim(),
      arzuCloudKey: _key.text.trim(),
      outputDir: _out.text.trim(),
      exteriorWall: _parse(_ext, _c.exteriorWall),
      interiorWall: _parse(_int, _c.interiorWall),
      wetWall: _parse(_wet, _c.wetWall),
    );
    ref.read(configProvider.notifier).update(updated);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: AppTheme.surface,
      child: Container(
        width: 480,
        padding: const EdgeInsets.all(20),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Sozlamalar',
                  style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.text)),
              const SizedBox(height: 16),
              _label('AI dvigatel'),
              SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(value: false, label: Text('Vertex AI')),
                  ButtonSegment(value: true, label: Text('Arzu Cloud')),
                ],
                selected: {_c.useCloud},
                onSelectionChanged: (s) =>
                    setState(() => _c = _c.copyWith(useCloud: s.first)),
              ),
              const SizedBox(height: 14),
              if (!_c.useCloud) ...[
                _label('Vertex modeli'),
                _dropdown(kVertexModels, _c.model,
                    (v) => setState(() => _c = _c.copyWith(model: v)),
                    label: vertexModelLabel),
              ] else ...[
                _label('Arzu Cloud modeli'),
                _dropdown(kArzuCloudModels, _c.cloudModel,
                    (v) => setState(() => _c = _c.copyWith(cloudModel: v))),
                const SizedBox(height: 12),
                _label('Backend URL'),
                _field(_url),
                const SizedBox(height: 12),
                _label('Arzu Cloud kaliti (X-Arzu-Key)'),
                _field(_key, obscure: true),
              ],
              const SizedBox(height: 12),
              _label('DXF / AutoCAD sinx papkasi (bo‘sh = Hujjatlar/ArzuCAD)'),
              _field(_out),
              const SizedBox(height: 14),
              _label('Devor qalinligi (mm) — AI shu standartni ishlatadi'),
              Row(
                children: [
                  Expanded(child: _numField('Tashqi', _ext)),
                  const SizedBox(width: 8),
                  Expanded(child: _numField('Ichki', _int)),
                  const SizedBox(width: 8),
                  Expanded(child: _numField('Sanuzel', _wet)),
                ],
              ),
              const SizedBox(height: 14),
              _label('Ijodkorlik (temperature): ${_c.temperature.toStringAsFixed(2)}'),
              Slider(
                value: _c.temperature,
                min: 0,
                max: 1,
                divisions: 20,
                activeColor: AppTheme.accent,
                onChanged: (v) =>
                    setState(() => _c = _c.copyWith(temperature: v)),
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('Bekor')),
                  const SizedBox(width: 8),
                  FilledButton(
                      style: FilledButton.styleFrom(
                          backgroundColor: AppTheme.accent,
                          foregroundColor: Colors.black),
                      onPressed: _apply,
                      child: const Text('Saqlash')),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _label(String s) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Text(s,
            style: const TextStyle(color: AppTheme.textDim, fontSize: 12)),
      );

  Widget _field(TextEditingController c, {bool obscure = false}) => TextField(
        controller: c,
        obscureText: obscure,
        style: const TextStyle(color: AppTheme.text, fontSize: 13),
        decoration: InputDecoration(
          isDense: true,
          filled: true,
          fillColor: AppTheme.surfaceAlt,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
        ),
      );

  Widget _numField(String label, TextEditingController c) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: const TextStyle(color: AppTheme.textDim, fontSize: 10)),
          const SizedBox(height: 3),
          TextField(
            controller: c,
            keyboardType: TextInputType.number,
            style: const TextStyle(color: AppTheme.text, fontSize: 13),
            decoration: InputDecoration(
              isDense: true,
              filled: true,
              fillColor: AppTheme.surfaceAlt,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
            ),
          ),
        ],
      );

  Widget _dropdown(
          List<String> items, String value, void Function(String) onChanged,
          {String Function(String)? label}) =>
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
            color: AppTheme.surfaceAlt,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: AppTheme.border)),
        child: DropdownButtonHideUnderline(
          child: DropdownButton<String>(
            value: items.contains(value) ? value : items.first,
            isExpanded: true,
            dropdownColor: AppTheme.surfaceAlt,
            style: const TextStyle(color: AppTheme.text, fontSize: 13),
            items: items
                .map((m) => DropdownMenuItem(
                    value: m, child: Text(label != null ? label(m) : m)))
                .toList(),
            onChanged: (v) {
              if (v != null) onChanged(v);
            },
          ),
        ),
      );
}
