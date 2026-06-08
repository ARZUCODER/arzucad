import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';

import '../../models/chat_message.dart';
import '../../models/tool_call.dart';
import '../../theme/app_theme.dart';

class MessageBubble extends StatelessWidget {
  final ChatMessage message;
  const MessageBubble({super.key, required this.message});

  @override
  Widget build(BuildContext context) {
    final isUser = message.role == MessageRole.user;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment:
            isUser ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(isUser ? LucideIcons.user : LucideIcons.bot_message_square,
                  size: 14, color: isUser ? AppTheme.accent2 : AppTheme.accent),
              const SizedBox(width: 6),
              Text(isUser ? 'Siz' : 'ArzuCAD',
                  style: TextStyle(
                      fontSize: 11,
                      color: AppTheme.textDim,
                      fontWeight: FontWeight.w600)),
            ],
          ),
          const SizedBox(height: 4),
          if (message.attachments.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                children: message.attachments.map((a) => _thumb(a)).toList(),
              ),
            ),
          if (message.text.trim().isNotEmpty)
            Container(
              constraints: const BoxConstraints(maxWidth: 560),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: isUser ? AppTheme.surfaceAlt : AppTheme.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppTheme.border),
              ),
              child: SelectableText(message.text,
                  style: const TextStyle(
                      color: AppTheme.text, height: 1.45, fontSize: 13.5)),
            ),
          if (message.toolCalls.isNotEmpty) _ToolGroup(calls: message.toolCalls),
          if (message.thinking != null) _ThinkingLine(message: message),
          if (message.error != null)
            Container(
              margin: const EdgeInsets.only(top: 6),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppTheme.danger.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppTheme.danger.withValues(alpha: 0.4)),
              ),
              child: Text(message.error!,
                  style: const TextStyle(color: AppTheme.danger, fontSize: 12)),
            ),
          if (!isUser && message.totalTokens > 0)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text('${message.totalTokens} token',
                  style: TextStyle(color: AppTheme.textDim, fontSize: 10)),
            ),
        ],
      ),
    );
  }

  Widget _thumb(String path) {
    final f = File(path);
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: f.existsSync()
          ? Image.file(f, width: 90, height: 90, fit: BoxFit.cover)
          : Container(
              width: 90,
              height: 90,
              color: AppTheme.surfaceAlt,
              child: const Icon(LucideIcons.file, color: AppTheme.textDim),
            ),
    );
  }
}

class _ThinkingLine extends StatefulWidget {
  final ChatMessage message;
  const _ThinkingLine({required this.message});

  @override
  State<_ThinkingLine> createState() => _ThinkingLineState();
}

class _ThinkingLineState extends State<_ThinkingLine> {
  static const _phrases = [
    'O‘ylayapman',
    'Rejani tuzyapman',
    'Geometriyani hisoblayapman',
    'Devorlarni joylashtiryapman',
    'O‘lchamlarni qo‘yyapman',
    'Qatlamlarni tartiblayapman',
    'Deyarli tayyor',
  ];
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final secs = DateTime.now().difference(widget.message.startedAt).inSeconds;
    final raw = widget.message.thinking ?? '';
    final generic = raw.toLowerCase().contains('yapman');
    final label = generic ? _phrases[(secs ~/ 3) % _phrases.length] : raw;
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(
              width: 12,
              height: 12,
              child: CircularProgressIndicator(
                  strokeWidth: 2, color: AppTheme.accent)),
          const SizedBox(width: 8),
          Text('$label… ',
              style: const TextStyle(color: AppTheme.textDim, fontSize: 12)),
          Text('${secs}s',
              style: AppTheme.mono(size: 11, color: AppTheme.accent)),
        ],
      ),
    );
  }
}

class _ToolGroup extends StatefulWidget {
  final List<ToolCall> calls;
  const _ToolGroup({required this.calls});

  @override
  State<_ToolGroup> createState() => _ToolGroupState();
}

class _ToolGroupState extends State<_ToolGroup> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final calls = widget.calls;
    final running = calls.any((c) => c.status == ToolStatus.running);
    final errors = calls.where((c) => c.status == ToolStatus.error).length;
    final color = errors > 0
        ? AppTheme.danger
        : running
            ? AppTheme.accent2
            : AppTheme.accent;
    final status = running
        ? 'bajarilyapti…'
        : errors > 0
            ? '$errors xato'
            : 'bajarildi';
    return Container(
      margin: const EdgeInsets.only(top: 6),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppTheme.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: () => setState(() => _open = !_open),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              child: Row(
                children: [
                  Icon(_open ? LucideIcons.chevron_down : LucideIcons.chevron_right,
                      size: 15, color: AppTheme.textDim),
                  const SizedBox(width: 6),
                  Icon(LucideIcons.drafting_compass, size: 13, color: color),
                  const SizedBox(width: 8),
                  Text('${calls.length} amal · $status',
                      style: AppTheme.mono(size: 11.5, color: AppTheme.text)),
                  if (running) ...[
                    const SizedBox(width: 8),
                    const SizedBox(
                        width: 11,
                        height: 11,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: AppTheme.accent2)),
                  ],
                ],
              ),
            ),
          ),
          if (_open)
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 0, 10, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [for (final tc in calls) _ToolChip(call: tc)],
              ),
            ),
        ],
      ),
    );
  }
}

class _ToolChip extends StatelessWidget {
  final ToolCall call;
  const _ToolChip({required this.call});

  @override
  Widget build(BuildContext context) {
    final err = call.status == ToolStatus.error;
    final running = call.status == ToolStatus.running;
    final color = err
        ? AppTheme.danger
        : running
            ? AppTheme.accent2
            : AppTheme.accent;
    return Container(
      margin: const EdgeInsets.only(top: 5),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
              running
                  ? LucideIcons.loader
                  : err
                      ? LucideIcons.circle_x
                      : LucideIcons.circle_check,
              size: 13,
              color: color),
          const SizedBox(width: 8),
          Flexible(
            child: Text(call.summary,
                style: AppTheme.mono(size: 11.5, color: AppTheme.text),
                overflow: TextOverflow.ellipsis),
          ),
          if (err && call.result?.error != null) ...[
            const SizedBox(width: 8),
            Flexible(
              child: Text(call.result!.error!,
                  style: AppTheme.mono(size: 10.5, color: AppTheme.danger),
                  overflow: TextOverflow.ellipsis),
            ),
          ],
        ],
      ),
    );
  }
}
