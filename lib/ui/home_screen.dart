import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/app_config.dart';
import '../providers/providers.dart';
import '../services/autocad_bridge.dart';
import '../services/pdf_exporter.dart';
import '../theme/app_theme.dart';
import 'history_sheet.dart';
import 'settings_screen.dart';
import 'widgets/cad_canvas.dart';
import 'widgets/composer.dart';
import 'widgets/message_bubble.dart';

String _fmtTokens(int n) {
  if (n >= 1000) return '${(n / 1000).toStringAsFixed(1)}k token';
  return '$n token';
}

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      body: Column(
        children: [
          const _TopBar(),
          Expanded(
            child: Row(
              children: const [
                SizedBox(width: 440, child: _ChatPane()),
                VerticalDivider(width: 1, color: AppTheme.border),
                Expanded(child: _CanvasPane()),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TopBar extends ConsumerWidget {
  const _TopBar();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final config = ref.watch(configProvider);
    final chat = ref.watch(chatProvider);
    final engine = config.useCloud
        ? 'Arzu Cloud · ${config.cloudModel}'
        : vertexModelLabel(config.model);
    return Container(
      height: 52,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: const BoxDecoration(
        color: AppTheme.surface,
        border: Border(bottom: BorderSide(color: AppTheme.border)),
      ),
      child: Row(
        children: [
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                  colors: [AppTheme.accent, AppTheme.accent2]),
              borderRadius: BorderRadius.circular(7),
            ),
            child: const Icon(LucideIcons.drafting_compass,
                size: 16, color: Colors.black),
          ),
          const SizedBox(width: 10),
          const Text('ArzuCAD',
              style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.text)),
          const SizedBox(width: 8),
          const Text('AI draftsman for AutoCAD',
              style: TextStyle(fontSize: 11, color: AppTheme.textDim)),
          const Spacer(),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: AppTheme.surfaceAlt,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppTheme.border),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(LucideIcons.cpu, size: 12, color: AppTheme.accent),
                const SizedBox(width: 6),
                Text(engine,
                    style: AppTheme.mono(size: 11, color: AppTheme.textDim)),
              ],
            ),
          ),
          if (chat.totalTokens > 0) ...[
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: AppTheme.surfaceAlt,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppTheme.border),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(LucideIcons.coins, size: 12, color: AppTheme.accent2),
                  const SizedBox(width: 6),
                  Text(_fmtTokens(chat.totalTokens),
                      style: AppTheme.mono(size: 11, color: AppTheme.textDim)),
                ],
              ),
            ),
          ],
          const SizedBox(width: 8),
          IconButton(
            tooltip: 'Tarix',
            onPressed: () => showDialog(
                context: context, builder: (_) => const HistorySheet()),
            icon: const Icon(LucideIcons.history,
                size: 18, color: AppTheme.textDim),
          ),
          IconButton(
            tooltip: 'Yangi chizma',
            onPressed: () => ref.read(chatProvider).newSession(),
            icon: const Icon(LucideIcons.file_plus,
                size: 18, color: AppTheme.textDim),
          ),
          IconButton(
            tooltip: 'Sozlamalar',
            onPressed: () => showDialog(
                context: context, builder: (_) => const SettingsSheet()),
            icon: const Icon(LucideIcons.settings,
                size: 18, color: AppTheme.textDim),
          ),
        ],
      ),
    );
  }
}

class _ChatPane extends ConsumerWidget {
  const _ChatPane();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final chat = ref.watch(chatProvider);
    final scroll = ScrollController();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (scroll.hasClients) {
        scroll.jumpTo(scroll.position.maxScrollExtent);
      }
    });
    return Column(
      children: [
        Expanded(
          child: chat.messages.isEmpty
              ? const _EmptyState()
              : ListView.builder(
                  controller: scroll,
                  padding: const EdgeInsets.all(14),
                  itemCount: chat.messages.length,
                  itemBuilder: (_, i) =>
                      MessageBubble(message: chat.messages[i]),
                ),
        ),
        Composer(
          busy: chat.busy,
          onCancel: chat.cancel,
          onSend: (text, attach) => chat.send(text, attachments: attach),
        ),
      ],
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    final ideas = [
      '3×4 m yotoqxona plani, eshik va o‘lchamlar bilan',
      '2 xonali kvartira plani chiz',
      'M10 boltning frontal ko‘rinishi',
      'Diametri 100 mm flanец, 6 ta teshik bilan',
    ];
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(LucideIcons.drafting_compass,
                size: 40, color: AppTheme.accent),
            const SizedBox(height: 12),
            const Text('ArzuCAD bilan chizishni boshlang',
                style: TextStyle(
                    color: AppTheme.text,
                    fontSize: 15,
                    fontWeight: FontWeight.w600)),
            const SizedBox(height: 6),
            const Text(
                'Tabiiy tilda so‘rang — AI chizmani yaratadi, DXF qiladi va AutoCAD‘ga yuboradi.',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppTheme.textDim, fontSize: 12)),
            const SizedBox(height: 18),
            ...ideas.map((s) => Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: AppTheme.surface,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AppTheme.border),
                  ),
                  child: Text(s,
                      style: const TextStyle(
                          color: AppTheme.textDim, fontSize: 12)),
                )),
          ],
        ),
      ),
    );
  }
}

class _CanvasPane extends ConsumerWidget {
  const _CanvasPane();

  Future<void> _pdf(BuildContext context, WidgetRef ref) async {
    final cad = ref.read(cadProvider);
    final config = ref.read(configProvider);
    if (cad.document.entities.isEmpty) return;
    try {
      final path = await PdfExporter.export(cad.project, config.outputDir);
      await launchUrl(Uri.file(path));
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          backgroundColor: AppTheme.surfaceAlt,
          content: Text('PDF tayyor: $path',
              style: const TextStyle(color: AppTheme.text)),
        ));
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          backgroundColor: AppTheme.danger,
          content: Text('PDF xato: $e'),
        ));
      }
    }
  }

  Future<void> _sync(BuildContext context, WidgetRef ref, bool open) async {
    final cad = ref.read(cadProvider);
    final config = ref.read(configProvider);
    try {
      final paths = await AutocadBridge.sync(cad.document, config.outputDir);
      if (open) {
        await launchUrl(Uri.file(paths.dxf));
      }
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          backgroundColor: AppTheme.surfaceAlt,
          content: Text(
              open ? 'DXF ochilmoqda: ${paths.dxf}' : 'Saqlandi: ${paths.dir}',
              style: const TextStyle(color: AppTheme.text)),
        ));
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          backgroundColor: AppTheme.danger,
          content: Text('Xato: $e'),
        ));
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cad = ref.watch(cadProvider);
    return Column(
      children: [
        if (cad.project.sheets.length > 1) _SheetTabs(cad: cad),
        Expanded(
          child: Stack(
            children: [
              const Positioned.fill(child: CadCanvas()),
              Positioned(
                top: 12,
                right: 12,
          child: Column(
            children: [
              _toolBtn(LucideIcons.external_link, 'DXF ochish (AutoCAD)',
                  () => _sync(context, ref, true)),
              const SizedBox(height: 8),
              _toolBtn(LucideIcons.file_text, 'PDF yuklab olish',
                  () => _pdf(context, ref)),
              const SizedBox(height: 8),
              _toolBtn(LucideIcons.save, 'DXF + script saqlash',
                  () => _sync(context, ref, false)),
              const SizedBox(height: 8),
              _toolBtn(LucideIcons.trash_2, 'Tozalash', () {
                final c = ref.read(cadProvider);
                c.document.clear();
                c.bump();
              }),
                ],
              ),
            ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _toolBtn(IconData icon, String tip, VoidCallback onTap) {
    return Tooltip(
      message: tip,
      child: Material(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: onTap,
          child: Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: AppTheme.border),
            ),
            child: Icon(icon, size: 18, color: AppTheme.text),
          ),
        ),
      ),
    );
  }
}

class _SheetTabs extends StatelessWidget {
  final CadController cad;
  const _SheetTabs({required this.cad});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 38,
      decoration: const BoxDecoration(
        color: AppTheme.surface,
        border: Border(bottom: BorderSide(color: AppTheme.border)),
      ),
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        itemCount: cad.project.sheets.length,
        separatorBuilder: (_, _) => const SizedBox(width: 6),
        itemBuilder: (_, i) {
          final s = cad.project.sheets[i];
          final activeTab = i == cad.project.active;
          return InkWell(
            borderRadius: BorderRadius.circular(7),
            onTap: () => cad.setActive(i),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: activeTab ? AppTheme.surfaceAlt : Colors.transparent,
                borderRadius: BorderRadius.circular(7),
                border: Border.all(
                    color: activeTab ? AppTheme.accent : AppTheme.border),
              ),
              child: Row(
                children: [
                  Icon(LucideIcons.file,
                      size: 12,
                      color: activeTab ? AppTheme.accent : AppTheme.textDim),
                  const SizedBox(width: 6),
                  Text(s.name,
                      style: TextStyle(
                          fontSize: 12,
                          color: activeTab ? AppTheme.text : AppTheme.textDim)),
                  if (cad.project.sheets.length > 1) ...[
                    const SizedBox(width: 6),
                    GestureDetector(
                      onTap: () => cad.removeSheet(i),
                      child: const Icon(LucideIcons.x,
                          size: 12, color: AppTheme.textDim),
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
