import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:firebase_ai/firebase_ai.dart' as fbai;
import 'package:path/path.dart' as pp;

import '../models/app_config.dart';
import '../models/chat_message.dart';
import '../models/tool_call.dart';
import 'arzu_cloud_service.dart';
import 'cad_executor.dart';
import 'cad_tools.dart';

class AgentService {
  final CadExecutor executor;
  AgentService(this.executor);

  static const int maxIterations = 30;
  static const int _maxConsecutiveFailures = 3;
  static const int _maxNudges = 3;

  int _counter = 0;
  String _id() => '${DateTime.now().microsecondsSinceEpoch}_${_counter++}';

  String _mime(String path) {
    switch (pp.extension(path).toLowerCase()) {
      case '.png':
        return 'image/png';
      case '.jpg':
      case '.jpeg':
        return 'image/jpeg';
      case '.webp':
        return 'image/webp';
      case '.gif':
        return 'image/gif';
      default:
        return 'image/png';
    }
  }

  Future<void> runTurn({
    required AppConfig config,
    required String userText,
    required List<ChatMessage> prior,
    required ChatMessage assistant,
    required void Function() onUpdate,
    List<String> attachments = const [],
    bool Function()? isCancelled,
  }) async {
    if (config.useCloud) {
      await _runCloudTurn(config, userText, prior, assistant, onUpdate, isCancelled);
    } else {
      await _runVertexTurn(
          config, userText, prior, assistant, onUpdate, attachments, isCancelled);
    }
  }

  Future<void> _runVertexTurn(
    AppConfig config,
    String userText,
    List<ChatMessage> prior,
    ChatMessage assistant,
    void Function() onUpdate,
    List<String> attachments,
    bool Function()? isCancelled,
  ) async {
    final history = <fbai.Content>[];
    for (final m in prior) {
      if (m.text.trim().isEmpty && m.toolCalls.isEmpty) continue;
      if (m.role == MessageRole.user) {
        history.add(fbai.Content.text(m.text));
      } else {
        var content = m.text;
        if (m.toolCalls.isNotEmpty) {
          content += '\n\n${m.toolCalls.map((tc) => '[${tc.name}]').join(' ')}';
        }
        if (content.trim().isNotEmpty) {
          history.add(fbai.Content.model([fbai.TextPart(content.trim())]));
        }
      }
    }

    final parts = <fbai.Part>[fbai.TextPart(userText)];
    for (final path in attachments) {
      try {
        final f = File(path);
        if (f.existsSync()) {
          parts.add(fbai.InlineDataPart(_mime(path), f.readAsBytesSync()));
        }
      } catch (_) {}
    }
    history.add(fbai.Content('user', parts));

    final loc = (config.model.startsWith('gemini-3') ||
            config.model.contains('preview'))
        ? 'global'
        : null;
    final model = fbai.FirebaseAI.vertexAI(location: loc).generativeModel(
      model: config.model,
      tools: [fbai.Tool.functionDeclarations(buildVertexTools())],
      systemInstruction: fbai.Content.system(
          buildSystemPrompt(config.exteriorWall, config.interiorWall, config.wetWall)),
      generationConfig: fbai.GenerationConfig(temperature: config.temperature),
    );

    assistant.thinking = 'O‘ylayapman…';
    onUpdate();

    var iterations = 0;
    var consecutiveFailures = 0;
    while (iterations++ < maxIterations) {
      if (isCancelled?.call() ?? false) {
        assistant.error = 'To‘xtatildi.';
        onUpdate();
        return;
      }

      String streamed;
      List<fbai.FunctionCall> calls;
      try {
        final r = await _vertexGen(model, history, assistant, onUpdate);
        streamed = r.text;
        calls = r.calls;
      } catch (e) {
        assistant.thinking = null;
        if (e.toString().contains('Unhandled format') &&
            (assistant.text.trim().isNotEmpty || assistant.toolCalls.isNotEmpty)) {
          onUpdate();
          return;
        }
        assistant.error = e.toString();
        onUpdate();
        return;
      }

      if (calls.isEmpty) break;

      final executed = <ToolCall>[];
      for (final call in calls) {
        if (isCancelled?.call() ?? false) break;
        final tc = ToolCall(
          id: _id(),
          name: call.name,
          args: Map<String, Object?>.from(call.args),
          textAnchor: assistant.text.length,
        );
        assistant.toolCalls.add(tc);
        assistant.thinking = tc.summary;
        executed.add(tc);
        onUpdate();

        final raw = await executor.invoke(tc.name, tc.args,
            config: config, isCancelled: isCancelled);
        tc.result = ToolResult(ok: raw.ok, output: raw.output, error: raw.error);
        tc.status = raw.ok ? ToolStatus.done : ToolStatus.error;
        onUpdate();
      }

      assistant.thinking = 'O‘ylayapman…';
      onUpdate();

      history.add(fbai.Content.model([
        if (streamed.isNotEmpty) fbai.TextPart(streamed),
        ...calls,
      ]));
      history.add(fbai.Content('function', [
        ...executed.map((tc) => fbai.FunctionResponse(tc.name, {
              'ok': tc.result!.ok,
              if (tc.result!.output != null) 'output': tc.result!.output,
              if (tc.result!.error != null) 'error': tc.result!.error,
            })),
      ]));

      if (_tripFailure(executed.any((tc) => tc.result?.ok == false),
          () => ++consecutiveFailures, () => consecutiveFailures = 0, assistant)) {
        break;
      }
    }
    assistant.thinking = null;
    onUpdate();
  }

  Future<({String text, List<fbai.FunctionCall> calls})> _vertexGen(
    fbai.GenerativeModel model,
    List<fbai.Content> history,
    ChatMessage assistant,
    void Function() onUpdate,
  ) async {
    final buf = StringBuffer();
    final calls = <fbai.FunctionCall>[];
    var first = true;
    await for (final chunk in model.generateContentStream(history)) {
      final t = chunk.text;
      if (t != null && t.isNotEmpty) {
        if (first && assistant.text.isNotEmpty && !assistant.text.endsWith('\n')) {
          assistant.text += '\n\n';
        }
        first = false;
        assistant.text += t;
        buf.write(t);
        onUpdate();
      }
      for (final c in chunk.functionCalls) {
        calls.add(c);
      }
      final u = chunk.usageMetadata;
      if (u != null) {
        assistant.inputTokens = u.promptTokenCount ?? assistant.inputTokens;
        assistant.outputTokens = u.candidatesTokenCount ?? assistant.outputTokens;
        assistant.totalTokens = u.totalTokenCount ?? assistant.totalTokens;
      }
    }
    onUpdate();
    return (text: buf.toString(), calls: calls);
  }

  Future<void> _runCloudTurn(
    AppConfig config,
    String userText,
    List<ChatMessage> prior,
    ChatMessage assistant,
    void Function() onUpdate,
    bool Function()? isCancelled,
  ) async {
    final cloud =
        ArzuCloudService(baseUrl: config.arzuCloudUrl, apiKey: config.arzuCloudKey);
    final native = cloudModelSupportsNativeTools(config.cloudModel);

    final history = <Map<String, dynamic>>[
      {
        'role': 'system',
        'content':
            buildSystemPrompt(config.exteriorWall, config.interiorWall, config.wetWall) +
                (native ? '' : buildToolProtocolText()),
      },
    ];
    for (final m in prior) {
      if (m.text.trim().isNotEmpty) {
        history.add({
          'role': m.role == MessageRole.user ? 'user' : 'assistant',
          'content': m.text,
        });
      }
      if (m.toolCalls.isNotEmpty) {
        history.add({
          'role': 'assistant',
          'content': '',
          'tool_calls': m.toolCalls
              .map((tc) => {
                    'type': 'function',
                    'function': {'name': tc.name, 'arguments': tc.args},
                  })
              .toList(),
        });
        for (final tc in m.toolCalls) {
          if (tc.result != null) {
            history.add({
              'role': 'tool',
              'name': tc.name,
              'content': tc.result!.output ?? tc.result!.error ?? '',
            });
          }
        }
      }
    }
    history.add({'role': 'user', 'content': userText});

    final tools = native ? buildCloudTools() : <Map<String, dynamic>>[];

    assistant.thinking = 'O‘ylayapman (Arzu Cloud)…';
    onUpdate();

    var iterations = 0;
    var consecutiveFailures = 0;
    var nudges = 0;
    while (iterations++ < maxIterations) {
      if (isCancelled?.call() ?? false) {
        assistant.error = 'To‘xtatildi.';
        onUpdate();
        return;
      }
      final currentToolCalls = <dynamic>[];
      final iterText = StringBuffer();
      var firstChunk = true;
      try {
        await for (final chunk in cloud.streamChat(
            model: config.cloudModel,
            messages: history,
            tools: tools,
            temperature: config.temperature,
            isCancelled: isCancelled)) {
          if (isCancelled?.call() ?? false) return;
          if (chunk.text != null && chunk.text!.isNotEmpty) {
            if (firstChunk && assistant.text.isNotEmpty &&
                !assistant.text.endsWith('\n')) {
              assistant.text += '\n\n';
            }
            firstChunk = false;
            assistant.text += chunk.text!;
            iterText.write(chunk.text!);
            onUpdate();
          }
          if (chunk.toolCalls != null) currentToolCalls.addAll(chunk.toolCalls!);
          if (chunk.inputTokens != null) assistant.inputTokens += chunk.inputTokens!;
          if (chunk.outputTokens != null) {
            assistant.outputTokens += chunk.outputTokens!;
            assistant.totalTokens += chunk.outputTokens!;
          }
        }
      } catch (e) {
        assistant.error = e.toString();
        assistant.thinking = null;
        onUpdate();
        return;
      }

      _extractJsonToolCall(assistant, currentToolCalls);

      if (currentToolCalls.isEmpty) {
        final said = iterText.toString().trim();
        final done = said.toLowerCase().contains('bajarildi');
        final conversational = said.isEmpty || said.endsWith('?');
        if (done || conversational || nudges >= _maxNudges) break;
        nudges++;
        if (said.isNotEmpty) history.add({'role': 'assistant', 'content': said});
        history.add({
          'role': 'user',
          'content':
              'Davom et — tasvirlab to‘xtama, kerakli tool(lar)ni HOZIR chaqir. '
                  'Hammasi tugaganda "Bajarildi!" deb yoz.',
        });
        assistant.thinking = 'Davom etyapman…';
        onUpdate();
        continue;
      }
      nudges = 0;

      history.add(
          {'role': 'assistant', 'content': '', 'tool_calls': currentToolCalls});
      var hadFailure = false;
      for (final call in currentToolCalls) {
        if (isCancelled?.call() ?? false) break;
        final func = call['function'];
        final tc = ToolCall(
          id: _id(),
          name: func['name'],
          args: Map<String, Object?>.from(func['arguments'] ?? {}),
          textAnchor: assistant.text.length,
        );
        assistant.toolCalls.add(tc);
        assistant.thinking = tc.summary;
        onUpdate();
        final raw = await executor.invoke(tc.name, tc.args,
            config: config, isCancelled: isCancelled);
        tc.result = ToolResult(ok: raw.ok, output: raw.output, error: raw.error);
        tc.status = raw.ok ? ToolStatus.done : ToolStatus.error;
        if (!raw.ok) hadFailure = true;
        onUpdate();
        history.add({
          'role': 'tool',
          'name': tc.name,
          'content': tc.result!.output ?? tc.result!.error ?? '',
        });
      }

      if (_tripFailure(hadFailure, () => ++consecutiveFailures,
          () => consecutiveFailures = 0, assistant)) {
        break;
      }
      assistant.thinking = 'O‘ylayapman (Arzu Cloud)…';
      onUpdate();
    }
    assistant.thinking = null;
    onUpdate();
  }

  void _extractJsonToolCall(ChatMessage assistant, List<dynamic> calls) {
    if (calls.isNotEmpty) return;
    var text = assistant.text.trim();
    if (text.isEmpty) return;
    if (text.contains('```json')) {
      text = text.split('```json').last.split('```').first.trim();
    } else if (text.contains('```')) {
      text = text.split('```').last.split('```').first.trim();
    }
    if (text.contains('"name"') &&
        (text.contains('"arguments"') || text.contains('"args"'))) {
      var arr = text.replaceAll(RegExp(r'\}\s*\{'), '},{');
      if (!arr.startsWith('[')) arr = '[$arr';
      if (!arr.endsWith(']')) arr = '$arr]';
      try {
        final parsed = jsonDecode(arr);
        if (parsed is List) {
          var found = false;
          for (final item in parsed) {
            if (item is Map && item.containsKey('name')) {
              calls.add({
                'function': {
                  'name': item['name'],
                  'arguments': item['arguments'] ?? item['args'] ?? {},
                },
              });
              found = true;
            }
          }
          if (found) assistant.text = '';
        }
      } catch (_) {}
    }
  }

  bool _tripFailure(bool hadFailure, int Function() inc, void Function() reset,
      ChatMessage assistant) {
    if (!hadFailure) {
      reset();
      return false;
    }
    if (inc() >= _maxConsecutiveFailures) {
      assistant.text +=
          '\n\n⚠️ Bir necha urinishda xato bartaraf etilmadi. To‘xtatdim — qo‘shimcha yo‘nalish bering.';
      return true;
    }
    return false;
  }
}
