import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/app_config.dart';
import '../models/cad_document.dart';
import '../models/cad_project.dart';
import '../models/chat_message.dart';
import '../services/agent_service.dart';
import '../services/cad_executor.dart';
import '../services/config_store.dart';
import '../services/session_store.dart';

class CadController extends ChangeNotifier {
  final CadProject project = CadProject();
  CadDocument get document => project.current;
  void bump() => notifyListeners();
  void setActive(int i) {
    project.active = i.clamp(0, project.sheets.length - 1);
    notifyListeners();
  }

  void removeSheet(int i) {
    project.removeSheet(i);
    notifyListeners();
  }
}

final cadProvider = ChangeNotifierProvider<CadController>((ref) {
  return CadController();
});

class ConfigController extends StateNotifier<AppConfig> {
  ConfigController() : super(const AppConfig()) {
    _load();
  }

  Future<void> _load() async {
    state = await ConfigStore.load();
  }

  void update(AppConfig config) {
    state = config;
    ConfigStore.save(config);
  }
}

final configProvider =
    StateNotifierProvider<ConfigController, AppConfig>((ref) {
  return ConfigController();
});

class ChatController extends ChangeNotifier {
  final Ref ref;
  ChatController(this.ref);

  final List<ChatMessage> messages = [];
  bool busy = false;
  bool _cancel = false;
  int _counter = 0;
  String _sessionId = '${DateTime.now().microsecondsSinceEpoch}';

  String _id() => '${DateTime.now().microsecondsSinceEpoch}_${_counter++}';

  int get totalTokens =>
      messages.fold(0, (sum, m) => sum + m.totalTokens);

  void cancel() => _cancel = true;

  Future<void> _persist() async {
    if (messages.isEmpty) return;
    final cad = ref.read(cadProvider);
    await SessionStore.upsert(Session(
      id: _sessionId,
      title: Session.titleFrom(messages),
      createdAt: DateTime.now(),
      tokens: totalTokens,
      messages: messages.map((m) => m.toJson()).toList(),
      drawing: cad.project.toJson(),
    ));
  }

  Future<void> newSession() async {
    await _persist();
    messages.clear();
    final cad = ref.read(cadProvider);
    cad.project.reset();
    cad.bump();
    _sessionId = '${DateTime.now().microsecondsSinceEpoch}';
    notifyListeners();
  }

  Future<void> loadSession(Session s) async {
    await _persist();
    messages
      ..clear()
      ..addAll(s.messages.asMap().entries.map(
          (e) => ChatMessage.fromJson('${s.id}_${e.key}', e.value)));
    final cad = ref.read(cadProvider);
    cad.project.loadJson(s.drawing);
    cad.bump();
    _sessionId = s.id;
    notifyListeners();
  }

  Future<void> send(String text, {List<String> attachments = const []}) async {
    if (busy || (text.trim().isEmpty && attachments.isEmpty)) return;
    busy = true;
    _cancel = false;

    var effective = text.trim();
    if (effective.isEmpty && attachments.isNotEmpty) {
      effective =
          'Biriktirilgan rasm/shablonni diqqat bilan o‘rganib, undagi planni CAD chizma sifatida real o‘lchamlarda qayta yarat.';
    }

    final user = ChatMessage(
      id: _id(),
      role: MessageRole.user,
      text: text.trim().isEmpty ? '🖼 (rasm biriktirildi)' : text.trim(),
      attachments: List.of(attachments),
    );
    messages.add(user);

    final assistant = ChatMessage(id: _id(), role: MessageRole.model);
    messages.add(assistant);
    notifyListeners();

    final cad = ref.read(cadProvider);
    final executor = CadExecutor(cad.project, cad.bump);
    final agent = AgentService(executor);
    final config = ref.read(configProvider);

    try {
      await agent.runTurn(
        config: config,
        userText: effective,
        prior: messages.sublist(0, messages.length - 2),
        assistant: assistant,
        attachments: attachments,
        onUpdate: notifyListeners,
        isCancelled: () => _cancel,
      );
    } catch (e) {
      assistant.error = e.toString();
    } finally {
      assistant.thinking = null;
      busy = false;
      notifyListeners();
      await _persist();
    }
  }
}

final chatProvider = ChangeNotifierProvider<ChatController>((ref) {
  return ChatController(ref);
});
