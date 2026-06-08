import 'dart:io';

import 'package:desktop_drop/desktop_drop.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_lucide/flutter_lucide.dart';

import '../../theme/app_theme.dart';

class Composer extends StatefulWidget {
  final bool busy;
  final void Function(String text, List<String> attachments) onSend;
  final VoidCallback onCancel;
  const Composer({
    super.key,
    required this.busy,
    required this.onSend,
    required this.onCancel,
  });

  @override
  State<Composer> createState() => _ComposerState();
}

class _ComposerState extends State<Composer> {
  final _controller = TextEditingController();
  final _focus = FocusNode();
  final List<String> _attachments = [];

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  static const _imageExt = {'.png', '.jpg', '.jpeg', '.webp', '.gif', '.bmp'};

  void _addPaths(Iterable<String> paths) {
    final imgs = paths.where((p) => _imageExt.contains(_ext(p)));
    if (imgs.isEmpty) return;
    setState(() {
      for (final p in imgs) {
        if (!_attachments.contains(p)) _attachments.add(p);
      }
    });
  }

  String _ext(String path) {
    final i = path.lastIndexOf('.');
    return i < 0 ? '' : path.substring(i).toLowerCase();
  }

  Future<void> _pick() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        allowMultiple: true,
        type: FileType.image,
        dialogTitle: 'Rasm / shablon biriktirish',
      );
      if (result != null) {
        _addPaths(result.files.map((f) => f.path).whereType<String>());
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          backgroundColor: Colors.red.shade900,
          content: Text('Rasm tanlashda xato: $e'),
        ));
      }
    }
  }

  void _submit() {
    final text = _controller.text.trim();
    if (text.isEmpty && _attachments.isEmpty) return;
    widget.onSend(text, List.of(_attachments));
    _controller.clear();
    setState(_attachments.clear);
    _focus.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    return DropTarget(
      onDragDone: (detail) =>
          _addPaths(detail.files.map((f) => f.path).whereType<String>()),
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: const BoxDecoration(
          color: AppTheme.surface,
          border: Border(top: BorderSide(color: AppTheme.border)),
        ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_attachments.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                children: _attachments.asMap().entries.map((e) {
                  return Stack(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: Image.file(File(e.value),
                            width: 56, height: 56, fit: BoxFit.cover),
                      ),
                      Positioned(
                        right: 0,
                        top: 0,
                        child: GestureDetector(
                          onTap: () => setState(() => _attachments.removeAt(e.key)),
                          child: Container(
                            decoration: const BoxDecoration(
                                color: Colors.black87, shape: BoxShape.circle),
                            child: const Icon(LucideIcons.x,
                                size: 14, color: Colors.white),
                          ),
                        ),
                      ),
                    ],
                  );
                }).toList(),
              ),
            ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              IconButton(
                tooltip: 'Rasm / shablon biriktirish',
                onPressed: widget.busy ? null : _pick,
                icon: const Icon(LucideIcons.image_plus,
                    color: AppTheme.textDim, size: 20),
              ),
              Expanded(
                child: KeyboardListener(
                  focusNode: FocusNode(),
                  onKeyEvent: (e) {
                    if (e is KeyDownEvent &&
                        e.logicalKey == LogicalKeyboardKey.enter &&
                        !HardwareKeyboard.instance.isShiftPressed) {
                      _submit();
                    }
                  },
                  child: TextField(
                    controller: _controller,
                    focusNode: _focus,
                    minLines: 1,
                    maxLines: 6,
                    style: const TextStyle(color: AppTheme.text, fontSize: 13.5),
                    decoration: InputDecoration(
                      hintText:
                          'Chizma so‘rang… masalan: "3x4 m yotoqxona plani, eshik va o‘lchamlar bilan"',
                      hintStyle:
                          const TextStyle(color: AppTheme.textDim, fontSize: 13),
                      filled: true,
                      fillColor: AppTheme.surfaceAlt,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: const BorderSide(color: AppTheme.border),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: const BorderSide(color: AppTheme.border),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: const BorderSide(color: AppTheme.accent),
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 10),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              widget.busy
                  ? IconButton(
                      onPressed: widget.onCancel,
                      icon: const Icon(LucideIcons.circle_stop,
                          color: AppTheme.danger, size: 24),
                    )
                  : IconButton.filled(
                      onPressed: _submit,
                      style: IconButton.styleFrom(
                          backgroundColor: AppTheme.accent),
                      icon: const Icon(LucideIcons.send,
                          color: Colors.black, size: 18),
                    ),
            ],
          ),
          ],
        ),
      ),
    );
  }
}
