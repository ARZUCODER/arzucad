import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/providers.dart';
import '../services/session_store.dart';
import '../theme/app_theme.dart';

class HistorySheet extends ConsumerStatefulWidget {
  const HistorySheet({super.key});

  @override
  ConsumerState<HistorySheet> createState() => _HistorySheetState();
}

class _HistorySheetState extends ConsumerState<HistorySheet> {
  List<Session> _sessions = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    final s = await SessionStore.load();
    if (mounted) {
      setState(() {
        _sessions = s;
        _loading = false;
      });
    }
  }

  String _when(DateTime d) {
    final now = DateTime.now();
    final diff = now.difference(d);
    if (diff.inMinutes < 1) return 'hozir';
    if (diff.inMinutes < 60) return '${diff.inMinutes} daqiqa oldin';
    if (diff.inHours < 24) return '${diff.inHours} soat oldin';
    return '${d.day}.${d.month}.${d.year}';
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: AppTheme.surface,
      child: Container(
        width: 460,
        height: 520,
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(LucideIcons.history, size: 18, color: AppTheme.accent),
                const SizedBox(width: 8),
                const Text('Tarix',
                    style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.text)),
                const Spacer(),
                Text('${_sessions.length} chizma',
                    style: const TextStyle(color: AppTheme.textDim, fontSize: 12)),
              ],
            ),
            const SizedBox(height: 12),
            Expanded(
              child: _loading
                  ? const Center(
                      child: CircularProgressIndicator(color: AppTheme.accent))
                  : _sessions.isEmpty
                      ? const Center(
                          child: Text('Hali saqlangan chizma yo‘q',
                              style: TextStyle(color: AppTheme.textDim)))
                      : ListView.separated(
                          itemCount: _sessions.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 8),
                          itemBuilder: (_, i) => _tile(_sessions[i]),
                        ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tile(Session s) {
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () async {
        await ref.read(chatProvider).loadSession(s);
        if (mounted) Navigator.of(context).pop();
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: AppTheme.surfaceAlt,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppTheme.border),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(s.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          color: AppTheme.text,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w500)),
                  const SizedBox(height: 3),
                  Text(
                      '${_when(s.createdAt)} · ${s.messages.length} xabar · ${s.tokens} token',
                      style: const TextStyle(
                          color: AppTheme.textDim, fontSize: 11)),
                ],
              ),
            ),
            IconButton(
              tooltip: 'O‘chirish',
              onPressed: () async {
                await SessionStore.delete(s.id);
                _refresh();
              },
              icon: const Icon(LucideIcons.trash_2,
                  size: 15, color: AppTheme.textDim),
            ),
          ],
        ),
      ),
    );
  }
}
